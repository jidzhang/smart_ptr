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
REM  Toolchains come from _detect_compilers.bat (the same records the
REM  test matrix uses), so this script holds no compiler lookup of its
REM  own - only the SDK year to Visual Studio year mapping:
REM     2004-2009  VS2005     2010-2012  VS2008     2013-2014  VS2010
REM     2015-2016  VS2012     2017-2019  VS2015     2020-2021  VS2017
REM     2022-2023  VS2019     2024-      VS2022
REM  (Community-maintained mapping; adjust if an SDK's own readme
REM  says otherwise.) A missing toolchain is reported as SKIP.
REM  SDKs from 2025 on compile with /std:c++17 (their headers need it).
REM
REM  Exit code: 0 = at least one build ran and all passed;
REM             1 = a build failed; 2 = nothing could be built.
REM ============================================================
setlocal enabledelayedexpansion
cd /d "%~dp0"

set /a PASS=0
set /a FAIL=0
set /a SKIP=0
set "SDKDEFS=-DWIN32 -D_WINDOWS -D_ACRXAPP -DACADXAPP -DUNICODE -D_UNICODE"
set "WARN=-W3 -EHsc -O2 -wd4250 -wd4275"
set "PROBE=..\tests\arx_sdk_probe.cpp"

set "SDKROOT=C:\"
if not "%~1"=="" set "SDKROOT=%~1"

echo ============================================
echo  smart_ptr x ObjectARX SDK (compile only)
echo ============================================

call "%~dp0_detect_compilers.bat" >nul
set "LIST=%DETECTED_LIST%"

set "FOUND="
for /d %%D in ("%SDKROOT%\ObjectARX*") do (
    set "FOUND=1"
    call :one_sdk "%%~fD" "%%~nD"
)
if not defined FOUND (
    echo.
    echo   [SKIP] no ObjectARX* folder under %SDKROOT%
)

if exist "%LIST%" del "%LIST%" >nul 2>&1
for %%f in (_arx_*.obj _arx_err.txt) do if exist "%%f" del /q "%%f"

echo.
echo ============================================
echo  Passed: !PASS!   Failed: !FAIL!   Skipped: !SKIP!
echo ============================================
if !FAIL! neq 0 (
    echo  SOME BUILDS FAILED
    exit /b 1
)
if !PASS! equ 0 (
    echo  NOTHING WAS BUILT - no SDK / toolchain pair available
    exit /b 2
)
echo  ALL BUILT SDK / TOOLCHAIN PAIRS PASSED
exit /b 0

REM ============================================================
REM  one_sdk subroutine -- args: SDK_PATH SDK_NAME
REM  Sets SDK_DIR, SDK_YEAR and VSY (Visual Studio year) for :one_arch.
REM ============================================================
:one_sdk
set "SDK_DIR=%~1"
echo.
echo === %~2
REM The year is the first four characters after "ObjectARX" and must be
REM digits only; anything else (a bare "ObjectARX" folder, "ObjectARX 2024
REM SDK") is skipped instead of being spliced into an IF comparison.
set "REST=%~2"
set "REST=!REST:*ObjectARX=!"
set "SDK_YEAR=!REST:~0,4!"
set "BAD="
for /f "delims=0123456789" %%X in ("!SDK_YEAR!") do set "BAD=%%X"
if "!SDK_YEAR:~3,1!"=="" set "BAD=1"
if "!REST:~4,1!" neq "" set "BAD=1"
if defined BAD (
    echo   [SKIP] folder name does not carry a 4-digit SDK year
    set /a SKIP+=1
    goto :eof
)
call :vs_year !SDK_YEAR! VSY
if "!VSY!"=="0" (
    echo   [SKIP] no toolchain rule for SDK year !SDK_YEAR!
    set /a SKIP+=1
    goto :eof
)
for %%A in (x86 x64) do call :one_arch %%A
goto :eof

REM ============================================================
REM  one_arch subroutine -- arg: ARCH
REM  Uses SDK_DIR, SDK_YEAR, VSY from the caller. Skips an architecture
REM  the SDK does not ship or that has no toolchain.
REM ============================================================
:one_arch
set "ARCH=%~1"
set "PLAT=win32"
if "%ARCH%"=="x64" set "PLAT=x64"
if not exist "%SDK_DIR%\lib-%PLAT%" goto :eof
call :find_vc "!VSY!" %ARCH%
if not defined VCV (
    echo   [SKIP] %ARCH%: Visual Studio !VSY! %ARCH% not found by _detect_compilers.bat
    set /a SKIP+=1
    goto :eof
)
goto :build

REM  vs_year subroutine -- args: YEAR OUTVAR
REM  Maps an ObjectARX SDK year to a Visual Studio year; 0 = no rule.
:vs_year
set "Y=%~1"
set "R=0"
if %Y% LEQ 2009 set "R=2005"
if %Y% GEQ 2010 if %Y% LEQ 2012 set "R=2008"
if %Y% GEQ 2013 if %Y% LEQ 2014 set "R=2010"
if %Y% GEQ 2015 if %Y% LEQ 2016 set "R=2012"
if %Y% GEQ 2017 if %Y% LEQ 2019 set "R=2015"
if %Y% GEQ 2020 if %Y% LEQ 2021 set "R=2017"
if %Y% GEQ 2022 if %Y% LEQ 2023 set "R=2019"
if %Y% GEQ 2024 set "R=2022"
set "%~2=%R%"
goto :eof

REM  find_vc subroutine -- args: VS_YEAR ARCH
REM  Looks the compiler up in the detector's record list
REM  (LABEL;KIND;ARCH;TIER;SETUP;EXE, LABEL = VS<year>-<arch>) and sets
REM  VCV to its vcvarsall.bat, or leaves it empty.
:find_vc
set "VCV="
if not exist "%LIST%" goto :eof
set "WANT=VS%~1-%~2"
for /f "usebackq tokens=1,2,3,5 delims=;" %%a in ("%LIST%") do (
    if /i "%%b"=="msvc" (
        if "%%a"=="!WANT!" set "VCV=%%~d"
        if /i "%~2"=="x64" if "%%c"=="amd64" if "%%a"=="VS%~1-amd64" set "VCV=%%~d"
    )
)
goto :eof

REM ============================================================
REM  build subroutine -- no args
REM  Uses ARCH, SDK_DIR, SDK_YEAR, VSY, VCV from the caller. Each call
REM  runs in its own setlocal scope so one toolchain's environment never
REM  leaks into the next build; the local tally is carried out at endlocal.
REM ============================================================
:build
setlocal
set "TOKEN=%ARCH%"
if "%VSY%"=="2005" if "%ARCH%"=="x64" set "TOKEN=amd64"
call "%VCV%" %TOKEN% >nul 2>&1
where cl >nul 2>&1
if errorlevel 1 (
    echo   [SKIP] %ARCH%: cl not available after VS%VSY% setup
    endlocal & set /a SKIP+=1
    goto :eof
)
set "PINC="
if exist "%SDK_DIR%\inc-%PLAT%" set "PINC=-I"%SDK_DIR%\inc-%PLAT%""
set "STD="
if %SDK_YEAR% GEQ 2025 set "STD=/std:c++17"
set "FLAGS=-nologo %WARN% %STD% %SDKDEFS% -I"%SDK_DIR%\inc" %PINC%"
set /a P=0
set /a F=0
call :compile st  ""
call :compile mt  "-DSMART_PTR_TEST_MT=1"
endlocal & set /a PASS+=%P% & set /a FAIL+=%F%
goto :eof

REM  compile subroutine -- args: VARIANT DEFINE  (tallies local P / F)
:compile
cl %FLAGS% %~2 -I..\include -c %PROBE% -Fo_arx_%ARCH%_%~1.obj >_arx_err.txt 2>&1
if errorlevel 1 (
    echo   [FAIL] %ARCH% / %~1 / VS%VSY%
    findstr /c:"error" _arx_err.txt
    set /a F+=1
    goto :eof
)
echo   [PASS] %ARCH% / %~1 / VS%VSY%
set /a P+=1
goto :eof
