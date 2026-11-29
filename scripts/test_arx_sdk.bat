@echo off
REM ============================================================
REM  test_arx_sdk.bat - compile tests\arx_sdk_probe.cpp against
REM                      every ObjectARX SDK on this machine
REM
REM  Usage:  test_arx_sdk.bat [sdk_root]
REM          sdk_root defaults to C:\ ; the script picks up every
REM          <sdk_root>ObjectARX<year> folder it finds.
REM
REM  For each SDK and each architecture it ships (lib-win32 / lib-x64)
REM  the probe is compiled with both smart_ptr.h and smart_ptr_mt.h.
REM  Nothing is linked or run: SDK objects only exist inside AutoCAD.
REM  This checks that the headers compile against real SDK classes.
REM
REM  Toolchain per SDK year (the year of the ObjectARX folder):
REM     2004-2009  VS2005   VS80COMNTOOLS
REM     2010-2012  VS2008   VS90COMNTOOLS
REM     2013-2014  VS2010   VS100COMNTOOLS
REM     2015-2016  VS2012   VS110COMNTOOLS
REM     2017-2020  VS2015   VS140COMNTOOLS
REM     2021-2024  VS2019   (vswhere)
REM     2025-      VS2022   (vswhere), /std:c++17
REM  A missing toolchain is reported as SKIP, not as a failure.
REM ============================================================
setlocal enabledelayedexpansion
cd /d "%~dp0"

set /a PASS=0
set /a FAIL=0
set /a SKIP=0
set "SDKDEFS=-DWIN32 -D_WINDOWS -D_ACRXAPP -DACADXAPP -DUNICODE -D_UNICODE"
set "WARN=-W3 -EHsc -O2 -wd4250 -wd4275"
set "PROBE=..\tests\arx_sdk_probe.cpp"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" set "VSWHERE=%ProgramFiles%\Microsoft Visual Studio\Installer\vswhere.exe"

set "SDKROOT=C:\"
if not "%~1"=="" set "SDKROOT=%~1"

echo ============================================
echo  smart_ptr x ObjectARX SDK (compile only)
echo ============================================
set "FOUND="
for /d %%D in ("%SDKROOT%\ObjectARX*") do (    set "FOUND=1"
    call :one_sdk "%%~fD" "%%~nD"
)
if not defined FOUND (
    echo.
    echo   [SKIP] no ObjectARX* folder under %SDKROOT%
    exit /b 0
)

del _arx_err.txt >nul 2>&1
for %%f in (_arx_*.obj) do if exist "%%f" del /q "%%f"

echo.
echo ============================================
echo  Passed: !PASS!   Failed: !FAIL!   Skipped: !SKIP!
echo ============================================
if !FAIL! equ 0 (
    echo  ALL AVAILABLE SDK / TOOLCHAIN PAIRS PASSED
    exit /b 0
) else (
    echo  SOME BUILDS FAILED
    exit /b 1
)

REM ============================================================
REM  one_sdk subroutine -- args: SDK_PATH SDK_NAME
REM ============================================================
:one_sdk
set "SDK=%~1"
set "NAME=%~2"
set "YEAR=!NAME:ObjectARX=!"
if "!YEAR!"=="!NAME!" goto :eof
echo.
echo === !NAME!
call :toolchain !YEAR!
if not defined VCV (
    echo   [SKIP] no toolchain for SDK year !YEAR!
    set /a SKIP+=1
    goto :eof
)
echo   toolchain: !TSLABEL!  (^<!VCV!^)
if exist "!SDK!\lib-win32" call :build x86 "!SDK!"
if exist "!SDK!\lib-x64" call :build x64 "!SDK!"
goto :eof

REM ============================================================
REM  toolchain subroutine -- arg: YEAR
REM  Sets VCV (vcvarsall.bat) and TSLABEL, or leaves VCV empty.
REM ============================================================
:toolchain
set "VCV="
set "Y=%~1"
set "X64TOKEN=x64"
if %Y% LEQ 2009 set "TSLABEL=VS2005" & set "X64TOKEN=amd64" & set "V=%VS80COMNTOOLS%" & goto :comntools
if %Y% LEQ 2012 set "TSLABEL=VS2008" & set "V=%VS90COMNTOOLS%" & goto :comntools
if %Y% LEQ 2014 set "TSLABEL=VS2010" & set "V=%VS100COMNTOOLS%" & goto :comntools
if %Y% LEQ 2016 set "TSLABEL=VS2012" & set "V=%VS110COMNTOOLS%" & goto :comntools
if %Y% LEQ 2020 set "TSLABEL=VS2015" & set "V=%VS140COMNTOOLS%" & goto :comntools
if not exist "%VSWHERE%" goto :eof
REM  tag = year folder of the install path (2017 / 2019 / 2022 ...)
set "TAG=2019"
if %Y% GEQ 2025 set "TAG=2022"
call :vswhere_pick "%TAG%"
if not "%TAG%"=="2019" if not defined VCV call :vswhere_pick "2019"
if defined VCV set "TSLABEL=VS%TAG%"
goto :eof

:comntools
if not defined V goto :eof
set "VCV=!V!..\..\VC\vcvarsall.bat"
if not exist "!VCV!" set "VCV="
goto :eof

REM  vswhere_pick subroutine -- arg: TAG (year folder of the install path)
REM  Sets VCV to the vcvarsall.bat of the first install whose path
REM  contains the tag, or leaves it empty.
:vswhere_pick
set "VCV="
set "VSW_TMP=%TEMP%\_smart_ptr_vsinstall.tmp"
"%VSWHERE%" -all -products * -property installationPath > "%VSW_TMP%" 2>nul
for /f "usebackq delims=" %%P in ("%VSW_TMP%") do (
    if not defined VCV call :vswhere_try "%%~P" "%~1"
)
del "%VSW_TMP%" >nul 2>&1
goto :eof

:vswhere_try
REM  substring test instead of find: install paths hold "(x86)" that find would choke on
set "IP=%~1"
if "!IP:%~2=!"=="!IP!" goto :eof
set "VCA=%~1\VC\Auxiliary\Build\vcvarsall.bat"
if not exist "%VCA%" goto :eof
set "VCV=%VCA%"
goto :eof

REM ============================================================
REM  build subroutine -- args: ARCH SDK
REM  Uses VCV, X64TOKEN, TSLABEL, YEAR from the caller's scope.
REM ============================================================
:build
setlocal
set "ARCH=%~1"
set "SDK=%~2"
set "TOKEN=%ARCH%"
if /i "%ARCH%"=="x64" set "TOKEN=%X64TOKEN%"
call "%VCV%" %TOKEN% >nul 2>&1
where cl >nul 2>&1
if errorlevel 1 (
    echo   [SKIP] %ARCH%: cl not available after %TSLABEL% setup
    endlocal & set /a SKIP+=1
    goto :eof
)
set "PINC="
if exist "%SDK%\inc-win32" if /i "%ARCH%"=="x86" set "PINC=-I"%SDK%\inc-win32""
if exist "%SDK%\inc-x64" if /i "%ARCH%"=="x64" set "PINC=-I"%SDK%\inc-x64""
set "STD="
if %YEAR% GEQ 2025 set "STD=/std:c++17"
set "FLAGS=-nologo %WARN% %STD% %SDKDEFS% -I"%SDK%\inc" %PINC%"
set /a P=0
set /a F=0
call :compile st  ""             P F
call :compile mt  "-DSMART_PTR_TEST_MT=1" P F
endlocal & set /a PASS+=%P% & set /a FAIL+=%F%
goto :eof

REM  compile subroutine -- args: VARIANT DEFINE PVAR FVAR (names of the counters)
:compile
cl %FLAGS% %~2 -I..\include -c %PROBE% -Fo_arx_%ARCH%_%~1.obj >_arx_err.txt 2>&1
if errorlevel 1 (
    echo   [FAIL] %ARCH% / %~1 / %TSLABEL%
    findstr /c:"error" _arx_err.txt
    set /a %~4+=1
    goto :eof
)
echo   [PASS] %ARCH% / %~1 / %TSLABEL%
set /a %~3+=1
goto :eof
