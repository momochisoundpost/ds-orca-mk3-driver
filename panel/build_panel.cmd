@echo off
setlocal enabledelayedexpansion

set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "REPO_ROOT=%%~fI"

call "%REPO_ROOT%\scripts\toolchain_env.cmd" x64
if errorlevel 1 exit /b %ERRORLEVEL%

set "OUT_DIR=%REPO_ROOT%\build\x64\Release"
set "OBJ_DIR=%REPO_ROOT%\build\x64\obj\panel"
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%OBJ_DIR%" mkdir "%OBJ_DIR%"

set "CFLAGS=/nologo /W4 /WX /O2 /MT /EHsc /DUNICODE /D_UNICODE /D_WIN32_WINNT=0x0603 /DNTDDI_VERSION=0x06030000 /I"%REPO_ROOT%\shared" /I"%REPO_ROOT%\panel""

rc.exe /nologo /fo "%OBJ_DIR%\panel_ui.res" "%REPO_ROOT%\panel\panel_ui.rc"
if errorlevel 1 exit /b %ERRORLEVEL%

cl.exe %CFLAGS% /c "%REPO_ROOT%\panel\panel_backend.cpp" /Fo"%OBJ_DIR%\panel_backend.obj"
if errorlevel 1 exit /b %ERRORLEVEL%

cl.exe %CFLAGS% /c "%REPO_ROOT%\panel\volume_endpoint.cpp" /Fo"%OBJ_DIR%\volume_endpoint.obj"
if errorlevel 1 exit /b %ERRORLEVEL%

cl.exe %CFLAGS% /c "%REPO_ROOT%\panel\panel_ui.cpp" /Fo"%OBJ_DIR%\panel_ui.obj"
if errorlevel 1 exit /b %ERRORLEVEL%

cl.exe %CFLAGS% /c "%REPO_ROOT%\panel\ds_orca_panel.cpp" /Fo"%OBJ_DIR%\ds_orca_panel.obj"
if errorlevel 1 exit /b %ERRORLEVEL%

link.exe /nologo /SUBSYSTEM:WINDOWS,6.03 /OUT:"%OUT_DIR%\ds_orca_panel.exe" ^
    "%OBJ_DIR%\panel_backend.obj" "%OBJ_DIR%\volume_endpoint.obj" "%OBJ_DIR%\panel_ui.obj" "%OBJ_DIR%\ds_orca_panel.obj" "%OBJ_DIR%\panel_ui.res" ^
    kernel32.lib user32.lib gdi32.lib comctl32.lib shell32.lib advapi32.lib ole32.lib setupapi.lib
if errorlevel 1 exit /b %ERRORLEVEL%

echo Built %OUT_DIR%\ds_orca_panel.exe
exit /b 0
