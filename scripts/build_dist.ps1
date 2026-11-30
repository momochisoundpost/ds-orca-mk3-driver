<#
.SYNOPSIS
    Builds, audits, packages, and test-signs the DS-ORCA MK3 offline driver bundle.

.DESCRIPTION
    End-to-end airgap-friendly distribution pipeline:
      1. Builds ds_orca_uac2.sys (x64 WDM), ds_orca_asio64.dll, ds_orca_asio32.dll,
         ds_orca_panel.exe, test_core64/32.exe, asio_host_test64/32.exe, and wasapi_player64.exe.
      2. Runs test_core64/32, asio_host_test64/32 --unit, wasapi_player64 --self-test,
         and ds_orca_panel --self-test.
      3. Audits ds_orca_uac2.sys via tools\check_win81_imports.py.
      4. Generates/reuses build\cert\ds_orca_test_root.{pfx,cer} without installing
         into LocalMachine\Root or modifying host testsigning state.
      5. Stages dist\ds-orca-mk3-driver\, signs PE binaries (SHA-256, offline),
         runs InfVerif & Inf2Cat (/os:6_3_X64,10_X64), signs .cat (SHA-256, offline),
         and verifies all signatures and 9 deliverables.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$SdkVer = '10.0.26100.0'
$TestCertSubject = 'CN=DS-ORCA MK3 Test Root'
$TestPfxPassword = 'ds-orca-test'

function Resolve-ToolchainRoot {
    $candidates = @()
    if ($env:DSORCA_TOOLCHAIN) {
        $candidates += $env:DSORCA_TOOLCHAIN
    }
    $candidates += (Join-Path $RepoRoot '.tools\toolchain')
    $candidates += (Join-Path (Split-Path -Parent (Split-Path -Parent $RepoRoot)) '.tools\toolchain')

    foreach ($cand in $candidates) {
        if ($cand -and (Test-Path (Join-Path $cand 'kits\Include'))) {
            return (Resolve-Path $cand).Path
        }
    }
    throw "Could not locate .tools\toolchain directory."
}

function Invoke-CheckedCmd {
    param(
        [Parameter(Mandatory = $true)][string]$CommandLine,
        [Parameter(Mandatory = $true)][string]$Description
    )
    Write-Host "==> $Description" -ForegroundColor Cyan
    & cmd.exe /d /c $CommandLine
    if ($LASTEXITCODE -ne 0) {
        throw "$Description failed with exit code $LASTEXITCODE."
    }
}

function Invoke-CheckedExe {
    param(
        [Parameter(Mandatory = $true)][string]$ExePath,
        [Parameter(Mandatory = $false)][AllowEmptyCollection()][string[]]$Arguments = @(),
        [Parameter(Mandatory = $true)][string]$Description
    )
    Write-Host "==> $Description" -ForegroundColor Cyan
    & $ExePath @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Description failed with exit code $LASTEXITCODE."
    }
}

function Ensure-TestCertificate {
    param(
        [Parameter(Mandatory = $true)][string]$CertDir
    )
    if (-not (Test-Path $CertDir)) {
        New-Item -ItemType Directory -Path $CertDir -Force | Out-Null
    }

    $pfxPath = Join-Path $CertDir 'ds_orca_test_root.pfx'
    $cerPath = Join-Path $CertDir 'ds_orca_test_root.cer'

    if ((Test-Path $pfxPath) -and (Test-Path $cerPath)) {
        Write-Host "==> Reusing existing project test certificate in $CertDir" -ForegroundColor Cyan
        return @{
            PfxPath = $pfxPath
            CerPath = $cerPath
        }
    }

    Write-Host "==> Generating SHA-256 project test certificate ($TestCertSubject)" -ForegroundColor Cyan
    $securePwd = ConvertTo-SecureString -String $TestPfxPassword -Force -AsPlainText
    $cert = $null
    try {
        $cert = New-SelfSignedCertificate `
            -Type CodeSigningCert `
            -HashAlgorithm SHA256 `
            -Subject $TestCertSubject `
            -FriendlyName 'DS-ORCA MK3 Test Root' `
            -CertStoreLocation 'Cert:\CurrentUser\My' `
            -KeyExportPolicy Exportable `
            -KeyLength 2048 `
            -NotAfter (Get-Date).AddYears(10)

        Export-PfxCertificate -Cert $cert -FilePath $pfxPath -Password $securePwd | Out-Null
        Export-Certificate -Cert $cert -FilePath $cerPath -Type CERT | Out-Null
    }
    finally {
        if ($cert -and $cert.Thumbprint) {
            $storePath = "Cert:\CurrentUser\My\$($cert.Thumbprint)"
            if (Test-Path $storePath) {
                Remove-Item -LiteralPath $storePath -DeleteKey -Force -ErrorAction SilentlyContinue
            }
        }
    }

    return @{
        PfxPath = $pfxPath
        CerPath = $cerPath
    }
}

function Invoke-SignToolVerifyRaw {
    param(
        [Parameter(Mandatory = $true)][string]$SignToolPath,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $SignToolPath @Arguments 2>&1
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevPref
    }
    return @{
        ExitCode = $code
        Text     = (($out | ForEach-Object { $_.ToString() }) -join "`n")
    }
}

function Verify-OfflineSignature {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string]$SignToolPath,
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$ExpectedRoot,
        [Parameter(Mandatory = $false)][string]$CatalogPath = ''
    )
    if (-not (Test-Path $FilePath)) {
        throw "Signed artifact missing: $FilePath"
    }

    if (-not $CatalogPath) {
        $sig = Get-AuthenticodeSignature -FilePath $FilePath
        if (-not $sig -or -not $sig.SignerCertificate) {
            throw "No Authenticode signature found on $FilePath"
        }
        if ($sig.Status -eq 'HashMismatch' -or $sig.Status -eq 'NotSigned') {
            throw "Authenticode signature invalid on $FilePath (Status=$($sig.Status): $($sig.StatusMessage))"
        }
        if ($sig.SignerCertificate.Thumbprint -ne $ExpectedRoot.Thumbprint) {
            throw "Signer thumbprint mismatch on $FilePath (got $($sig.SignerCertificate.Thumbprint), expected $($ExpectedRoot.Thumbprint))"
        }
        if ($sig.SignerCertificate.SignatureAlgorithm.FriendlyName -notmatch 'sha256') {
            throw "Expected SHA-256 signature algorithm on $FilePath, got $($sig.SignerCertificate.SignatureAlgorithm.FriendlyName)"
        }

        $chain = New-Object System.Security.Cryptography.X509Certificates.X509Chain
        $chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::NoCheck
        $chain.ChainPolicy.VerificationFlags = [System.Security.Cryptography.X509Certificates.X509VerificationFlags]::AllowUnknownCertificateAuthority
        [void]$chain.ChainPolicy.ExtraStore.Add($ExpectedRoot)
        if (-not $chain.Build($sig.SignerCertificate)) {
            $chainErrors = ($chain.ChainStatus | ForEach-Object { "$($_.Status): $($_.StatusInformation)" }) -join '; '
            throw "Certificate chain build failed for $FilePath ($chainErrors)"
        }
    }

    $verifyArgs = if ($CatalogPath) {
        @('verify', '/pa', '/v', '/c', $CatalogPath, $FilePath)
    } else {
        @('verify', '/pa', '/v', $FilePath)
    }

    $res = Invoke-SignToolVerifyRaw -SignToolPath $SignToolPath -Arguments $verifyArgs
    if ($res.ExitCode -eq 0) {
        Write-Host "    [PASS] signtool verify /pa: $FilePath (trusted)" -ForegroundColor Green
        return
    }

    $untrustedOnly = ($res.Text -match 'not trusted by the trust provider' -or $res.Text -match '0x800B0109')
    $hasHashError = ($res.Text -match 'did not verify' -or $res.Text -match 'corrupt' -or $res.Text -match 'No signature found')
    $matchesRoot = ($res.Text -match $ExpectedRoot.Thumbprint)
    $inCatalogOk = (-not $CatalogPath) -or ($res.Text -match 'File is signed in catalog')
    if ($untrustedOnly -and -not $hasHashError -and $matchesRoot -and $inCatalogOk) {
        $label = if ($CatalogPath) { "catalog-verified ($((Split-Path -Leaf $CatalogPath)))" } else { "SHA-256 embedded signature verified" }
        Write-Host "    [PASS] $(Split-Path -Leaf $FilePath): $label, chains to $($ExpectedRoot.Thumbprint) (root not installed on clean host)" -ForegroundColor Green
        return
    }

    throw "signtool verify failed unexpectedly for $FilePath (exit=$($res.ExitCode)):`n$($res.Text)"
}

Push-Location $RepoRoot
try {
    $ToolchainRoot = Resolve-ToolchainRoot
    $KitsRoot = Join-Path $ToolchainRoot 'kits'
    $SignTool = Join-Path $KitsRoot "bin\$SdkVer\x64\signtool.exe"
    $Inf2Cat = Join-Path $KitsRoot "bin\$SdkVer\x86\Inf2Cat.exe"
    $InfVerif = Join-Path $KitsRoot "tools\$SdkVer\x64\infverif.exe"

    if (-not (Test-Path $SignTool)) { throw "signtool.exe not found at $SignTool" }
    if (-not (Test-Path $Inf2Cat)) { throw "Inf2Cat.exe not found at $Inf2Cat" }

    # 1. Build kernel driver, ASIO DLLs + test hosts, tray control panel, and VM verification tools
    Invoke-CheckedCmd -CommandLine "`"$RepoRoot\driver\build_driver.cmd`"" -Description 'Build ds_orca_uac2.sys (x64 WDM)'
    Invoke-CheckedCmd -CommandLine "`"$RepoRoot\asio\build_asio.cmd`"" -Description 'Build dual-arch ASIO DLLs and asio_host_test'
    Invoke-CheckedCmd -CommandLine "`"$RepoRoot\panel\build_panel.cmd`"" -Description 'Build ds_orca_panel.exe (Win 8.1 x64)'
    Invoke-CheckedCmd -CommandLine "`"$RepoRoot\tests\build_vm_tools.cmd`"" -Description 'Build wasapi_player64.exe (Win 8.1 x64)'

    # 2. Build and run C11 core unit tests (x64 and x86)
    foreach ($arch in @('x64', 'x86')) {
        $suffix = if ($arch -eq 'x64') { '64' } else { '32' }
        $objDir = Join-Path $RepoRoot "build\$arch"
        if (-not (Test-Path $objDir)) { New-Item -ItemType Directory -Path $objDir -Force | Out-Null }
        $coreExe = Join-Path $RepoRoot "build\test_core$suffix.exe"
        $compileCmd = "`"$RepoRoot\scripts\toolchain_env.cmd`" $arch cl /nologo /TC /std:c11 /W4 /WX /O2 /I`"$RepoRoot`" /Fo`"$objDir\\`" /Fe:`"$coreExe`" `"$RepoRoot\core\uac2_desc.c`" `"$RepoRoot\core\cadence.c`" `"$RepoRoot\core\pcm24.c`" `"$RepoRoot\core\mixer_src.c`" `"$RepoRoot\tests\test_core.c`""
        Invoke-CheckedCmd -CommandLine $compileCmd -Description "Build test_core$suffix.exe ($arch)"
        Invoke-CheckedExe -ExePath $coreExe -Arguments @() -Description "Run test_core$suffix.exe"
    }

    # 3. Run ASIO unit compliance tests (x64 and x86), WASAPI player self-test, and control panel self-test
    $asioDll64 = Join-Path $RepoRoot 'build\x64\Release\ds_orca_asio64.dll'
    $asioDll32 = Join-Path $RepoRoot 'build\Win32\Release\ds_orca_asio32.dll'
    $sysPath = Join-Path $RepoRoot 'build\x64\Release\ds_orca_uac2.sys'
    $panelExe = Join-Path $RepoRoot 'build\x64\Release\ds_orca_panel.exe'

    Invoke-CheckedExe -ExePath (Join-Path $RepoRoot 'build\asio_host_test64.exe') -Arguments @('--unit', '--dll', $asioDll64) -Description 'Run asio_host_test64 --unit'
    Invoke-CheckedExe -ExePath (Join-Path $RepoRoot 'build\asio_host_test32.exe') -Arguments @('--unit', '--dll', $asioDll32) -Description 'Run asio_host_test32 --unit'
    Invoke-CheckedExe -ExePath (Join-Path $RepoRoot 'build\wasapi_player64.exe') -Arguments @('--self-test') -Description 'Run wasapi_player64 --self-test'
    Invoke-CheckedExe -ExePath $panelExe -Arguments @('--self-test') -Description 'Run ds_orca_panel --self-test'

    # 4. Static Windows 8.1 PE import & subsystem audit
    $pythonCmd = Get-Command python -ErrorAction SilentlyContinue
    if (-not $pythonCmd) { throw "python executable not found on PATH." }
    Invoke-CheckedExe -ExePath $pythonCmd.Source -Arguments @((Join-Path $RepoRoot 'tools\check_win81_imports.py'), '--verbose', $sysPath) -Description 'Static Windows 8.1 x64 PE import audit'

    # 5. Ensure project test signing certificate in build\cert (clean host stores untouched)
    $certFiles = Ensure-TestCertificate -CertDir (Join-Path $RepoRoot 'build\cert')

    # 6. Stage offline distribution directory
    $distDir = Join-Path $RepoRoot 'dist\ds-orca-mk3-driver'
    if (Test-Path $distDir) {
        Remove-Item -Path $distDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null

    $copyPairs = @(
        @($sysPath,                                    (Join-Path $distDir 'ds_orca_uac2.sys')),
        @((Join-Path $RepoRoot 'pkg\ds_orca_uac2.inf'), (Join-Path $distDir 'ds_orca_uac2.inf')),
        @($asioDll64,                                  (Join-Path $distDir 'ds_orca_asio64.dll')),
        @($asioDll32,                                  (Join-Path $distDir 'ds_orca_asio32.dll')),
        @($panelExe,                                   (Join-Path $distDir 'ds_orca_panel.exe')),
        @($certFiles.CerPath,                          (Join-Path $distDir 'ds_orca_test_root.cer')),
        @((Join-Path $RepoRoot 'pkg\install.bat'),     (Join-Path $distDir 'install.bat')),
        @((Join-Path $RepoRoot 'pkg\uninstall.bat'),   (Join-Path $distDir 'uninstall.bat'))
    )
    foreach ($pair in $copyPairs) {
        Copy-Item -Path $pair[0] -Destination $pair[1] -Force
    }

    $distSys = Join-Path $distDir 'ds_orca_uac2.sys'
    $distInf = Join-Path $distDir 'ds_orca_uac2.inf'
    $distCat = Join-Path $distDir 'ds_orca_uac2.cat'
    $distAsio64 = Join-Path $distDir 'ds_orca_asio64.dll'
    $distAsio32 = Join-Path $distDir 'ds_orca_asio32.dll'
    $distPanel = Join-Path $distDir 'ds_orca_panel.exe'

    # 7. Sign binaries BEFORE Inf2Cat so catalog hashes match signed PEs (offline, no /tr)
    foreach ($bin in @($distSys, $distAsio64, $distAsio32, $distPanel)) {
        Invoke-CheckedExe -ExePath $SignTool -Arguments @('sign', '/fd', 'SHA256', '/f', $certFiles.PfxPath, '/p', $TestPfxPassword, $bin) -Description "SHA-256 test-sign $(Split-Path -Leaf $bin)"
    }

    # 8. Validate INF via InfVerif if available
    if (Test-Path $InfVerif) {
        Invoke-CheckedExe -ExePath $InfVerif -Arguments @('/v', $distInf) -Description 'Run InfVerif on ds_orca_uac2.inf'
    } else {
        Write-Host "==> InfVerif.exe not found; skipping InfVerif" -ForegroundColor Yellow
    }

    # 9. Generate catalog for Windows 8.1 x64 and Windows 10/11 x64
    Invoke-CheckedExe -ExePath $Inf2Cat -Arguments @("/driver:$distDir", '/os:6_3_X64,10_X64') -Description 'Generate catalog via Inf2Cat (/os:6_3_X64,10_X64)'
    if (-not (Test-Path $distCat)) {
        throw "Inf2Cat did not produce expected catalog: $distCat"
    }

    # 10. Sign catalog offline (SHA-256, no /tr)
    Invoke-CheckedExe -ExePath $SignTool -Arguments @('sign', '/fd', 'SHA256', '/f', $certFiles.PfxPath, '/p', $TestPfxPassword, $distCat) -Description 'SHA-256 test-sign ds_orca_uac2.cat'

    # 11. Verify signatures against ds_orca_test_root.cer without polluting LocalMachine stores
    Write-Host "==> Verifying SHA-256 Authenticode signatures against ds_orca_test_root.cer" -ForegroundColor Cyan
    $rootCertObj = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($certFiles.CerPath)
    foreach ($signedArtifact in @($distSys, $distCat, $distAsio64, $distAsio32, $distPanel)) {
        Verify-OfflineSignature -FilePath $signedArtifact -SignToolPath $SignTool -ExpectedRoot $rootCertObj
    }
    Verify-OfflineSignature -FilePath $distInf -SignToolPath $SignTool -ExpectedRoot $rootCertObj -CatalogPath $distCat
    Verify-OfflineSignature -FilePath $distSys -SignToolPath $SignTool -ExpectedRoot $rootCertObj -CatalogPath $distCat

    # 12. Verify exact 9 deliverables in dist\ds-orca-mk3-driver
    $expectedFiles = @(
        'ds_orca_uac2.sys',
        'ds_orca_uac2.inf',
        'ds_orca_uac2.cat',
        'ds_orca_asio64.dll',
        'ds_orca_asio32.dll',
        'ds_orca_panel.exe',
        'ds_orca_test_root.cer',
        'install.bat',
        'uninstall.bat'
    )
    $actualFiles = @(Get-ChildItem -Path $distDir -File | Select-Object -ExpandProperty Name)
    foreach ($req in $expectedFiles) {
        if ($actualFiles -notcontains $req) {
            throw "Missing expected deliverable in ${distDir}: $req"
        }
    }
    if ($actualFiles.Count -ne $expectedFiles.Count) {
        throw "Unexpected extra files in ${distDir}: $($actualFiles -join ', ')"
    }

    Write-Host ""
    Write-Host "=== BUILD & PACKAGING SUCCEEDED ===" -ForegroundColor Green
    Write-Host "Bundle path: $distDir"
    Write-Host "Test Root:   $($rootCertObj.Subject) ($($rootCertObj.Thumbprint))"
    Write-Host "Deliverables ($($actualFiles.Count)):"
    foreach ($f in ($actualFiles | Sort-Object)) {
        $len = (Get-Item (Join-Path $distDir $f)).Length
        Write-Host ("  - {0,-24} {1,10} bytes" -f $f, $len)
    }
}
finally {
    Get-ChildItem -Path 'Cert:\CurrentUser\My' -ErrorAction SilentlyContinue |
        Where-Object { $_.Subject -like '*DS-ORCA*' } |
        ForEach-Object {
            Remove-Item -LiteralPath "Cert:\CurrentUser\My\$($_.Thumbprint)" -DeleteKey -Force -ErrorAction SilentlyContinue
        }
    Pop-Location
}
