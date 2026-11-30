@echo off
setlocal enabledelayedexpansion

echo === DS-ORCA MK3 Driver Offline Uninstaller ===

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
set "REG_EXE=reg.exe"
if exist "%SYS64%\reg.exe" set "REG_EXE=%SYS64%\reg.exe"

set "PANEL_DIR=%PF64%\DS-ORCA MK3"
set "PANEL_EXE=%PANEL_DIR%\ds_orca_panel.exe"

rem 1. Stop ds_orca_panel.exe BEFORE driver removal so no \ctrl handle stays open
echo Stopping DS-ORCA MK3 Control Panel if running...
if exist "%PANEL_EXE%" (
    "%PANEL_EXE%" --exit >nul 2>&1
) else if exist "%PKG_DIR%\ds_orca_panel.exe" (
    "%PKG_DIR%\ds_orca_panel.exe" --exit >nul 2>&1
)
taskkill /f /im ds_orca_panel.exe >nul 2>&1
ver >nul

rem 2. Remove autostart Run entry, PanelPath registry key, and installed panel directory
"%REG_EXE%" delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" /v "DS-ORCA MK3 Control Panel" /f /reg:64 >nul 2>&1
"%REG_EXE%" delete "HKLM\Software\DS-ORCA-MK3" /f /reg:64 >nul 2>&1
if exist "%PANEL_DIR%" (
    echo Removing "%PANEL_DIR%"...
    rmdir /s /q "%PANEL_DIR%"
    if exist "%PANEL_DIR%" (
        echo [WARN] Could not remove "%PANEL_DIR%" ^(file may be in use^).
    )
) else (
    echo [INFO] "%PANEL_DIR%" not present.
)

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
