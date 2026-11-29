@echo off
setlocal

pushd "%~dp0.."
set "REPO_ROOT=%CD%"

call "%REPO_ROOT%\scripts\toolchain_env.cmd" x64
if errorlevel 1 goto :fail

set "OBJ_DIR=%REPO_ROOT%\build\obj\x64\Release\vm_tools"
if not exist "%REPO_ROOT%\build" mkdir "%REPO_ROOT%\build"
if not exist "%OBJ_DIR%" mkdir "%OBJ_DIR%"

cl /nologo /MT /O2 /W4 /WX /GS /EHsc /std:c++17 ^
    /DUNICODE /D_UNICODE /DWIN32 /DNDEBUG /D_CONSOLE ^
    /D_WIN32_WINNT=0x0603 /DNTDDI_VERSION=0x06030000 ^
    /I"%REPO_ROOT%" ^
    /Fo"%OBJ_DIR%\wasapi_player.obj" ^
    /Fe:"%REPO_ROOT%\build\wasapi_player64.exe" ^
    "%REPO_ROOT%\tests\wasapi_player.cpp" ^
    /link /MACHINE:X64 /SUBSYSTEM:CONSOLE,6.03 /OPT:REF /OPT:ICF ole32.lib advapi32.lib user32.lib
if errorlevel 1 goto :fail

echo Built VM verification tools successfully.
popd
exit /b 0

:fail
echo VM tools build FAILED. 1>&2
popd
exit /b 1
