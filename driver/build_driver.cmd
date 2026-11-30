@echo off
setlocal enabledelayedexpansion

pushd "%~dp0.."
set "REPO_ROOT=%CD%"

call "%REPO_ROOT%\scripts\toolchain_env.cmd" km
if errorlevel 1 (
    popd
    exit /b 1
)

set "OUT_DIR=%REPO_ROOT%\build\x64\Release"
set "OBJ_DIR=%REPO_ROOT%\build\obj\x64\Release\driver"

if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%OBJ_DIR%" mkdir "%OBJ_DIR%"

set "CFLAGS=/nologo /kernel /W4 /WX /GS /D_AMD64_ /DNTDDI_VERSION=0x06030000 /D_WIN32_WINNT=0x0603 /DPOOL_NX_OPTIN=1 /Oi /O2 /I"%REPO_ROOT%" /c"
set "CPPFLAGS=/nologo /kernel /Zc:wchar_t /std:c++17 /GR- /EHs-c- /W4 /WX /GS /D_AMD64_ /DNTDDI_VERSION=0x06030000 /D_WIN32_WINNT=0x0603 /DPOOL_NX_OPTIN=1 /Oi /O2 /I"%REPO_ROOT%" /c"
set "LFLAGS=/nologo /MACHINE:X64 /DRIVER /SUBSYSTEM:NATIVE,6.03 /INTEGRITYCHECK /ENTRY:GsDriverEntry /OPT:REF /OPT:ICF /MERGE:_TEXT=.text /MERGE:_PAGE=PAGE /NODEFAULTLIB"

cl %CFLAGS% /Fo"%OBJ_DIR%\uac2_desc.obj" "%REPO_ROOT%\core\uac2_desc.c" || goto :fail
cl %CFLAGS% /Fo"%OBJ_DIR%\cadence.obj" "%REPO_ROOT%\core\cadence.c" || goto :fail
cl %CFLAGS% /Fo"%OBJ_DIR%\pcm24.obj" "%REPO_ROOT%\core\pcm24.c" || goto :fail
cl %CFLAGS% /Fo"%OBJ_DIR%\mixer_src.obj" "%REPO_ROOT%\core\mixer_src.c" || goto :fail
cl %CFLAGS% /Fo"%OBJ_DIR%\usb_uac2.obj" "%REPO_ROOT%\driver\usb_uac2.c" || goto :fail
cl %CFLAGS% /Fo"%OBJ_DIR%\usb_isoch.obj" "%REPO_ROOT%\driver\usb_isoch.c" || goto :fail
cl %CPPFLAGS% /Fo"%OBJ_DIR%\adapter.obj" "%REPO_ROOT%\driver\adapter.cpp" || goto :fail
cl %CPPFLAGS% /Fo"%OBJ_DIR%\asio_iface.obj" "%REPO_ROOT%\driver\asio_iface.cpp" || goto :fail
cl %CPPFLAGS% /Fo"%OBJ_DIR%\wavert.obj" "%REPO_ROOT%\driver\wavert.cpp" || goto :fail
cl %CPPFLAGS% /Fo"%OBJ_DIR%\topology.obj" "%REPO_ROOT%\driver\topology.cpp" || goto :fail

link %LFLAGS% /OUT:"%OUT_DIR%\ds_orca_uac2.sys" ^
    "%OBJ_DIR%\uac2_desc.obj" ^
    "%OBJ_DIR%\cadence.obj" ^
    "%OBJ_DIR%\pcm24.obj" ^
    "%OBJ_DIR%\mixer_src.obj" ^
    "%OBJ_DIR%\usb_uac2.obj" ^
    "%OBJ_DIR%\usb_isoch.obj" ^
    "%OBJ_DIR%\adapter.obj" ^
    "%OBJ_DIR%\asio_iface.obj" ^
    "%OBJ_DIR%\wavert.obj" ^
    "%OBJ_DIR%\topology.obj" ^
    ntoskrnl.lib hal.lib portcls.lib usbd.lib BufferOverflowFastFailK.lib || goto :fail

echo Built %OUT_DIR%\ds_orca_uac2.sys successfully.
popd
exit /b 0

:fail
echo Build FAILED. 1>&2
popd
exit /b 1
