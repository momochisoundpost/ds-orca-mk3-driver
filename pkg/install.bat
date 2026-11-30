@echo off
setlocal enabledelayedexpansion

echo === DS-ORCA MK3 Driver Offline Installer ===

rem 1. Verify administrator privileges
net session >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Administrator privileges are required. Please run as Administrator. 1>&2
    exit /b 1
)

set "PKG_DIR=%~dp0"
if "%PKG_DIR:~-1%"=="\" set "PKG_DIR=%PKG_DIR:~0,-1%"

set "SYS64=%SystemRoot%\System32"
if defined PROCESSOR_ARCHITEW6432 set "SYS64=%SystemRoot%\Sysnative"
set "SYS32=%SystemRoot%\SysWOW64"
set "PF64=%ProgramFiles%"
if defined ProgramW6432 set "PF64=%ProgramW6432%"

set "PNPUTIL_EXE=pnputil.exe"
if exist "%SYS64%\pnputil.exe" set "PNPUTIL_EXE=%SYS64%\pnputil.exe"
set "BCDEDIT_EXE=bcdedit.exe"
if exist "%SYS64%\bcdedit.exe" set "BCDEDIT_EXE=%SYS64%\bcdedit.exe"
set "REG_EXE=reg.exe"
if exist "%SYS64%\reg.exe" set "REG_EXE=%SYS64%\reg.exe"

set "PANEL_DIR=%PF64%\DS-ORCA MK3"
set "PANEL_EXE=%PANEL_DIR%\ds_orca_panel.exe"

set "NO_LAUNCH=0"
:parse_args
if "%~1"=="" goto :args_done
if /i "%~1"=="--no-launch" set "NO_LAUNCH=1"
if /i "%~1"=="/no-launch" set "NO_LAUNCH=1"
if /i "%~1"=="/silent" set "NO_LAUNCH=1"
shift
goto :parse_args
:args_done

rem Verify required package files exist
for %%F in (
    "ds_orca_uac2.inf"
    "ds_orca_uac2.sys"
    "ds_orca_uac2.cat"
    "ds_orca_test_root.cer"
    "ds_orca_asio64.dll"
    "ds_orca_asio32.dll"
    "ds_orca_panel.exe"
) do (
    if not exist "%PKG_DIR%\%%~F" (
        echo [ERROR] Missing required package file: %PKG_DIR%\%%~F 1>&2
        exit /b 1
    )
)

rem Stop any running ds_orca_panel.exe before updating driver or files
echo Stopping any running DS-ORCA MK3 Control Panel instance...
if exist "%PANEL_EXE%" (
    "%PANEL_EXE%" --exit >nul 2>&1
) else (
    "%PKG_DIR%\ds_orca_panel.exe" --exit >nul 2>&1
)
taskkill /f /im ds_orca_panel.exe >nul 2>&1
ver >nul

rem 2. Query bcdedit for testsigning status (warn clearly if not Yes)
set "TS_ENABLED=0"
for /f "tokens=1,2*" %%A in ('"%BCDEDIT_EXE%" /enum {current} 2^>nul ^| findstr /i testsigning') do (
    if /i "%%B"=="Yes" set "TS_ENABLED=1"
)
if "%TS_ENABLED%"=="0" (
    echo [WARN] Test Signing mode is NOT enabled ^(bcdedit testsigning != Yes^).
    echo [WARN] Windows 8.1/10/11 will not load test-signed ds_orca_uac2.sys until enabled:
    echo [WARN]   bcdedit /set testsigning on
    echo [WARN]   shutdown /r /t 0
) else (
    echo [OK] Test Signing mode is enabled.
)

rem 3. Import test root certificate offline into LocalMachine\Root and TrustedPublisher
echo Importing test root certificate into LocalMachine\Root...
certutil -addstore -f Root "%PKG_DIR%\ds_orca_test_root.cer"
if errorlevel 1 (
    echo [ERROR] Failed to import ds_orca_test_root.cer into Root store. 1>&2
    exit /b 1
)

echo Importing test root certificate into LocalMachine\TrustedPublisher...
certutil -addstore -f TrustedPublisher "%PKG_DIR%\ds_orca_test_root.cer"
if errorlevel 1 (
    echo [ERROR] Failed to import ds_orca_test_root.cer into TrustedPublisher store. 1>&2
    exit /b 1
)

rem 4. Install PnP driver package using Windows 8.1+ compatible pnputil flags
echo Installing WDM UAC2 driver package via pnputil -i -a...
"%PNPUTIL_EXE%" -i -a "%PKG_DIR%\ds_orca_uac2.inf"
set "PNP_RC=%ERRORLEVEL%"
if "%PNP_RC%"=="0" goto :pnp_ok
if "%PNP_RC%"=="3010" (
    echo [WARN] pnputil reported reboot required ^(exit code 3010^).
    goto :pnp_ok
)
if "%PNP_RC%"=="259" (
    echo [INFO] pnputil -i -a returned 259; ensuring package is staged via pnputil -a...
    "%PNPUTIL_EXE%" -a "%PKG_DIR%\ds_orca_uac2.inf"
    set "PNP_STAGE_RC=!ERRORLEVEL!"
    if "!PNP_STAGE_RC!"=="0" (
        echo [OK] Driver package staged or already up to date ^(re-plug device if not yet attached^).
        goto :pnp_ok
    )
    if "!PNP_STAGE_RC!"=="3010" (
        echo [WARN] pnputil -a reported reboot required ^(exit code 3010^).
        echo [OK] Driver package staged or already up to date ^(re-plug device if not yet attached^).
        goto :pnp_ok
    )
    if "!PNP_STAGE_RC!"=="259" (
        set "EXISTING_OEM_INF="
        for %%I in ("%SystemRoot%\INF\oem*.inf") do (
            if not defined EXISTING_OEM_INF (
                findstr /i /c:"ds_orca_uac2.sys" "%%~I" >nul 2>&1
                if not errorlevel 1 set "EXISTING_OEM_INF=%%~nxI"
            )
        )
        if defined EXISTING_OEM_INF (
            echo [OK] Driver package staged or already up to date as !EXISTING_OEM_INF! ^(re-plug device if not yet attached^).
            goto :pnp_ok
        )
    )
    echo [ERROR] pnputil -i -a returned 259 and pnputil -a failed with exit code !PNP_STAGE_RC!. 1>&2
    exit /b !PNP_STAGE_RC!
)
echo [ERROR] pnputil -i -a failed with exit code %PNP_RC%. 1>&2
exit /b %PNP_RC%

:pnp_ok

rem 5. Copy and register 64-bit and 32-bit ASIO COM DLLs
echo Installing 64-bit ASIO DLL to %SYS64%\ds_orca_asio64.dll...
copy /y "%PKG_DIR%\ds_orca_asio64.dll" "%SYS64%\ds_orca_asio64.dll" >nul
if errorlevel 1 (
    echo [ERROR] Failed to copy ds_orca_asio64.dll to %SYS64%. 1>&2
    exit /b 1
)
"%SYS64%\regsvr32.exe" /s "%SYS64%\ds_orca_asio64.dll"
if errorlevel 1 (
    echo [ERROR] Failed to register %SYS64%\ds_orca_asio64.dll. 1>&2
    exit /b 1
)

if exist "%SYS32%" (
    echo Installing 32-bit ASIO DLL to %SYS32%\ds_orca_asio32.dll...
    copy /y "%PKG_DIR%\ds_orca_asio32.dll" "%SYS32%\ds_orca_asio32.dll" >nul
    if errorlevel 1 (
        echo [ERROR] Failed to copy ds_orca_asio32.dll to %SYS32%. 1>&2
        exit /b 1
    )
    "%SYS32%\regsvr32.exe" /s "%SYS32%\ds_orca_asio32.dll"
    if errorlevel 1 (
        echo [ERROR] Failed to register %SYS32%\ds_orca_asio32.dll. 1>&2
        exit /b 1
    )
) else (
    echo [WARN] %SYS32% does not exist; skipping 32-bit ASIO DLL installation.
)

rem 6. Install DS-ORCA MK3 System-Tray Control Panel and register autostart
echo Installing DS-ORCA MK3 Control Panel to "%PANEL_EXE%"...
if not exist "%PANEL_DIR%" (
    mkdir "%PANEL_DIR%"
    if errorlevel 1 (
        echo [ERROR] Failed to create directory "%PANEL_DIR%". 1>&2
        exit /b 1
    )
)
copy /y "%PKG_DIR%\ds_orca_panel.exe" "%PANEL_EXE%" >nul
if errorlevel 1 (
    echo [ERROR] Failed to copy ds_orca_panel.exe to "%PANEL_DIR%". 1>&2
    exit /b 1
)

"%REG_EXE%" add "HKLM\Software\DS-ORCA-MK3" /v PanelPath /t REG_SZ /d "%PANEL_EXE%" /f /reg:64 >nul
if errorlevel 1 (
    echo [ERROR] Failed to write HKLM\Software\DS-ORCA-MK3\PanelPath. 1>&2
    exit /b 1
)

"%REG_EXE%" add "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" /v "DS-ORCA MK3 Control Panel" /t REG_SZ /d "\"%PANEL_EXE%\" --minimized" /f /reg:64 >nul
if errorlevel 1 (
    echo [ERROR] Failed to write HKLM\Software\Microsoft\Windows\CurrentVersion\Run autostart value. 1>&2
    exit /b 1
)

if "%NO_LAUNCH%"=="0" (
    echo Launching DS-ORCA MK3 Control Panel ^(minimized to tray^)...
    start "" "%PANEL_EXE%" --minimized
) else (
    echo [INFO] Skipping control panel launch ^(--no-launch specified^).
)

echo === DS-ORCA MK3 Driver installation completed successfully. ===
exit /b 0
