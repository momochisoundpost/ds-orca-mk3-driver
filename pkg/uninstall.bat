@echo off
setlocal enabledelayedexpansion

echo === DS-ORCA MK3 Driver Offline Uninstaller ===

net session >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Administrator privileges are required. Please run as Administrator. 1>&2
    exit /b 1
)

set "SYS64=%SystemRoot%\System32"
if defined PROCESSOR_ARCHITEW6432 set "SYS64=%SystemRoot%\Sysnative"
set "SYS32=%SystemRoot%\SysWOW64"

set "PNPUTIL_EXE=pnputil.exe"
if exist "%SYS64%\pnputil.exe" set "PNPUTIL_EXE=%SYS64%\pnputil.exe"

if exist "%SYS64%\ds_orca_asio64.dll" (
    echo Unregistering 64-bit ASIO DLL...
    "%SYS64%\regsvr32.exe" /u /s "%SYS64%\ds_orca_asio64.dll"
    del /f /q "%SYS64%\ds_orca_asio64.dll"
    if exist "%SYS64%\ds_orca_asio64.dll" (
        echo [WARN] Could not remove %SYS64%\ds_orca_asio64.dll ^(file may be in use^).
    )
) else (
    echo [INFO] %SYS64%\ds_orca_asio64.dll not present.
)

if exist "%SYS32%\ds_orca_asio32.dll" (
    echo Unregistering 32-bit ASIO DLL...
    "%SYS32%\regsvr32.exe" /u /s "%SYS32%\ds_orca_asio32.dll"
    del /f /q "%SYS32%\ds_orca_asio32.dll"
    if exist "%SYS32%\ds_orca_asio32.dll" (
        echo [WARN] Could not remove %SYS32%\ds_orca_asio32.dll ^(file may be in use^).
    )
) else (
    echo [INFO] %SYS32%\ds_orca_asio32.dll not present.
)

echo Enumerating Driver Store packages via pnputil -e...
set "FOUND_INF=0"
for /f "tokens=*" %%L in ('"%PNPUTIL_EXE%" -e 2^>nul ^| findstr /i \.inf') do (
    for %%T in (%%L) do (
        if /i "%%~xT"==".inf" (
            set "OEM_INF=%%~nxT"
            if exist "%SystemRoot%\INF\!OEM_INF!" (
                findstr /i /c:"ds_orca_uac2.sys" "%SystemRoot%\INF\!OEM_INF!" >nul 2>&1
                if not errorlevel 1 (
                    set "FOUND_INF=1"
                    echo Removing driver package !OEM_INF! via pnputil -f -d...
                    "%PNPUTIL_EXE%" -f -d "!OEM_INF!"
                    set "DEL_RC=!ERRORLEVEL!"
                    if not "!DEL_RC!"=="0" (
                        echo [WARN] pnputil -f -d "!OEM_INF!" failed with exit code !DEL_RC!.
                    )
                )
            )
        )
    )
)

if "%FOUND_INF%"=="0" (
    echo [INFO] No ds_orca_uac2.inf OEM package found in Driver Store.
)

echo === DS-ORCA MK3 Driver uninstallation complete. ===
exit /b 0
