@echo off
setlocal enabledelayedexpansion

echo ============================================
echo smart_ptr Full Test Suite
echo ============================================
echo.

REM --- Initialize MSVC environment (cl.exe / vcvars64.bat) ---
call "%~dp0_setup_msvc.bat"
if errorlevel 1 exit /b 1

REM --- Pin CWD to this script's folder so ..\tests and ..\include resolve ---
cd /d "%~dp0"

REM --- Remove stale artifacts; a binary still running cannot be deleted and
REM     would make the matching compile step fail with "Permission denied".
REM     Every artifact this script builds matches test_*.exe.
for %%f in (test_*.exe *.obj *.o *.pdb *.ilk _err.tmp) do (
    if exist "%%f" (
        del /q "%%f" >nul 2>&1
        if exist "%%f" echo   [WARN] %%f is locked by a running process - terminate it and retry
    )
)

set /a PASS=0
set /a FAIL=0

REM --- Per-suite test counts; single source for the [PASS] lines and the
REM     derived total in the summary, so the two cannot drift apart.
set /a T_ST=17
set /a T_MT=41
set /a T_COM=5
set /a T_RACE=5
set /a T_TS=8
set /a T_CATCH=39
set /a T_DISPOSE=7
set /a T_CXX98=17
set /a T_WEAK=28

:: --------------------------------------------
:: MSVC Tests
:: --------------------------------------------
echo === MSVC Tests ===
echo.

echo [1/11] smart_ptr.h (MSVC)...
cl -nologo -W4 -EHsc -utf-8 -O2 ..\tests\test_comprehensive.cpp -I..\include -Fetest_comprehensive_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_comprehensive_msvc.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_ST!/!T_ST!
        set /a PASS+=1
    )
)

echo [2/11] smart_ptr_mt.h (MSVC)...
cl -nologo -W4 -EHsc -utf-8 -O2 -Fetest_comprehensive_mt_msvc.exe ..\tests\test_comprehensive_mt.cpp -I..\include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_comprehensive_mt_msvc.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_MT!/!T_MT!
        set /a PASS+=1
    )
)

echo [3/11] test_com.cpp (MSVC)...
cl -nologo -W4 -EHsc -O2 -DUNICODE -D_UNICODE ..\tests\test_com.cpp -I..\include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_com.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_COM!/!T_COM!
        set /a PASS+=1
    )
)

:: --------------------------------------------
:: GCC Tests
:: --------------------------------------------
echo.
echo === GCC Tests ===
echo.

echo [4/11] smart_ptr.h (GCC)...
g++ -std=c++11 -Wall -O2 -o test_comprehensive_gcc.exe ../tests/test_comprehensive.cpp -I../include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_comprehensive_gcc.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_ST!/!T_ST!
        set /a PASS+=1
    )
)

echo [5/11] smart_ptr_mt.h (GCC)...
g++ -std=c++11 -Wall -O2 -o test_comprehensive_mt_gcc.exe ../tests/test_comprehensive_mt.cpp -I../include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_comprehensive_mt_gcc.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_MT!/!T_MT!
        set /a PASS+=1
    )
)

:: --------------------------------------------
:: Race Condition Stress Test
:: --------------------------------------------
echo.
echo === Race Condition ===
echo.

echo [6/11] stress test (MSVC + GCC)...
set /a RACE_PASS=0

cl -nologo -W4 -EHsc -utf-8 -O2 ..\tests\test_race_condition.cpp -I..\include -Fetest_race_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] MSVC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :race_done
)

"%CD%\test_race_msvc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] MSVC race test failed
    set /a FAIL+=1
    goto :race_done
)
set /a RACE_PASS+=1

g++ -O2 -std=c++11 -o test_race_gcc.exe ../tests/test_race_condition.cpp -I../include -pthread >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] GCC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :race_done
)

"%CD%\test_race_gcc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] GCC race test failed
    set /a FAIL+=1
    goto :race_done
)
set /a RACE_PASS+=1

echo   [PASS] MSVC + GCC
set /a PASS+=1
goto :race_end

:race_done
echo   MSVC !RACE_PASS!/2, GCC !RACE_PASS!/2

:race_end

:: --------------------------------------------
:: Thread Safety Stress Test
:: --------------------------------------------
echo.
echo === Thread Safety ===
echo.

echo [7/11] thread safety (MSVC + GCC)...
set /a TS_PASS=0

cl -nologo -W4 -EHsc -utf-8 -O2 ..\tests\test_thread_safety.cpp -I..\include -Fetest_thread_safety_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] MSVC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ts_done
)

"%CD%\test_thread_safety_msvc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] MSVC thread safety test failed
    set /a FAIL+=1
    goto :ts_done
)
set /a TS_PASS+=1

g++ -O2 -std=c++11 -o test_thread_safety_gcc.exe ../tests/test_thread_safety.cpp -I../include -pthread >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] GCC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ts_done
)

"%CD%\test_thread_safety_gcc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] GCC thread safety test failed
    set /a FAIL+=1
    goto :ts_done
)
set /a TS_PASS+=1

echo   [PASS] MSVC + GCC
set /a PASS+=1
goto :ts_end

:ts_done
echo   MSVC !TS_PASS!/2, GCC !TS_PASS!/2

:ts_end

:: --------------------------------------------
:: Unit Test (Catch2 framework, C++11)
:: --------------------------------------------
echo.
echo === Unit Test (Catch2) ===
echo.

echo [8/11] smart_ptr unit test (MSVC + GCC)...
set /a UT_PASS=0

cl -nologo -W4 -EHsc -utf-8 -O2 ..\tests\test_smart_ptr.cpp -I..\include -Fetest_smart_ptr_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] MSVC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ut_done
)

"%CD%\test_smart_ptr_msvc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] MSVC unit test failed
    set /a FAIL+=1
    goto :ut_done
)
set /a UT_PASS+=1

g++ -std=c++11 -Wall -O2 -o test_smart_ptr_gcc.exe ../tests/test_smart_ptr.cpp -I../include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] GCC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ut_done
)

"%CD%\test_smart_ptr_gcc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] GCC unit test failed
    set /a FAIL+=1
    goto :ut_done
)
set /a UT_PASS+=1

echo   [PASS] MSVC + GCC
set /a PASS+=1
goto :ut_end

:ut_done
echo   MSVC !UT_PASS!/2, GCC !UT_PASS!/2

:ut_end

:: --------------------------------------------
:: Dispose Semantics (type-erased deleter regression)
:: --------------------------------------------
echo.
echo === Dispose Semantics ===
echo.

echo [9/11] dispose semantics (MSVC + GCC)...
set /a DS_PASS=0

cl -nologo -W4 -EHsc -utf-8 -O2 ..\tests\test_dispose_semantics.cpp -I..\include -Fetest_dispose_semantics_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] MSVC compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ds_done
)

"%CD%\test_dispose_semantics_msvc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] MSVC dispose test failed
    set /a FAIL+=1
    goto :ds_done
)
set /a DS_PASS+=1

REM Warning gate: this file must stay clean under -Wall -Wextra -Werror.
REM No -O2 here: GCC -O2 inlining analysis emits unrelated use-after-free
REM false positives.
g++ -std=c++11 -Wall -Wextra -Werror -o test_dispose_semantics_gcc.exe ../tests/test_dispose_semantics.cpp -I../include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] GCC compile error ^(warning gate^)
    type _err.tmp 2>nul
    set /a FAIL+=1
    goto :ds_done
)

"%CD%\test_dispose_semantics_gcc.exe" >nul 2>&1
if not "!errorlevel!"=="0" (
    echo   [FAILED] GCC dispose test failed
    set /a FAIL+=1
    goto :ds_done
)
set /a DS_PASS+=1

echo   [PASS] MSVC + GCC
set /a PASS+=1
goto :ds_end

:ds_done
echo   MSVC !DS_PASS!/2, GCC !DS_PASS!/2

:ds_end

:: --------------------------------------------
:: C++98 Mode Check (GCC only)
:: --------------------------------------------
echo.
echo === C++98 Mode ===
echo.

echo [10/11] C++98 mode check (GCC)...
REM MSVC VS2015+ always takes the C++11 code path (_MSC_VER at least 1900),
REM even under /std:c++03, so only GCC can exercise the real C++98 branch.
REM Only the move tests compile to stubs in this mode; the cast tests run for real.
g++ -std=c++98 -Wall -O2 -o test_comprehensive_cxx98.exe ../tests/test_comprehensive.cpp -I../include >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error
    type _err.tmp 2>nul
    set /a FAIL+=1
) else (
    "%CD%\test_comprehensive_cxx98.exe" >nul 2>&1
    if not "!errorlevel!"=="0" (
        echo   [FAILED] Tests failed
        set /a FAIL+=1
    ) else (
        echo   [PASS] !T_CXX98!/!T_CXX98! ^(C++98 mode^)
        set /a PASS+=1
    )
)
REM weak_ptr truthiness has its own C++03 branch (safe bool); cover it with
REM both headers in real C++98 mode. Counted inside suite 10.
set /a W98_FAIL=0
for %%H in ("" "-DSMART_PTR_TEST_MT=1") do (
    call :gxx_case ../tests/test_weak_truth_cxx98.cpp test_weak_truth_gcc.exe c++98 "%%~H" "weak_ptr truth in C++98 mode %%~H"
    set /a W98_FAIL+=GXX_RC
)
if not "!W98_FAIL!"=="0" set /a FAIL+=1

:: --------------------------------------------
:: Weak Semantics + Compile-Fail Checks (MSVC + GCC)
:: --------------------------------------------
echo.
echo === Weak Semantics + Compile-Fail ===
echo.

echo [11/11] weak semantics + compile-fail checks (MSVC + GCC)...
REM Every compile_fail case keeps its offending statement on line 11; the
REM compiler error must be anchored at line 11 OF THE CASE FILE, so an
REM unrelated failure (bad include, syntax error, a diagnostic on line 11 of
REM some other file) cannot pass for the intended rejection.
set "CF_MSVC_ANCHOR=cf_[a-z_]*\.cpp(11):"
set "CF_GCC_ANCHOR=cf_[a-z_]*\.cpp:11:"
set /a WS_FAIL=0

call :ws_build "" smart_ptr.h
call :ws_build "-DSMART_PTR_TEST_MT=1" smart_ptr_mt.h

REM The case list is the directory itself: one check per case, header and
REM compiler, so adding a cf_*.cpp file needs no edit here.
set /a CF_PASS=0
set /a CF_FAIL=0
set /a T_CF=0
for %%F in (..\tests\compile_fail\cf_*.cpp) do (
    set /a T_CF+=1
    call :cf_build %%~nF "" smart_ptr.h
    call :cf_build %%~nF "-DSMART_PTR_TEST_MT=1" smart_ptr_mt.h
)
del _cf.tmp _cf_msvc.obj _cf_gcc.o 2>nul
set /a CF_ALL=T_CF*4

if not !WS_FAIL! equ 0 goto :ws_failed
if not !CF_FAIL! equ 0 goto :ws_failed
echo   compile-fail: !CF_PASS!/!CF_ALL! checks rejected as intended (MSVC + GCC)
set /a PASS+=1
goto :ws_end

:ws_failed
set /a FAIL+=1

:ws_end

:: --------------------------------------------
:: Summary
:: --------------------------------------------
echo.
echo ============================================
echo Results: !PASS!/11 suites passed, !FAIL!/11 failed
echo ============================================

del _err.tmp 2>nul

if !FAIL! equ 0 (
    set /a TOTAL=T_ST*2+T_MT*2+T_COM+T_RACE*2+T_TS*2+T_CATCH*2+T_DISPOSE*2+T_CXX98+T_WEAK*4
    echo.
    echo   smart_ptr.h:     !T_ST! tests (MSVC + GCC^)
    echo   smart_ptr_mt.h:  !T_MT! tests (MSVC + GCC^)
    echo   test_com.cpp:     !T_COM! tests (MSVC^)
    echo   race condition:   !T_RACE! tests x2 (MSVC + GCC^)
    echo   thread safety:   !T_TS! tests x2 (MSVC + GCC^)
    echo   smart_ptr (Catch2^): !T_CATCH! tests x2 (MSVC + GCC^)
    echo   dispose semantics: !T_DISPOSE! tests x2 (MSVC + GCC^)
    echo   C++98 mode (ST^):  !T_CXX98! tests (GCC^)
    echo   weak semantics:    !T_WEAK! tests x2 headers (MSVC + GCC^)
    echo   compile-fail:     !CF_ALL! checks rejected as intended (MSVC + GCC^)
    echo.
    echo   Total: !TOTAL! tests + !CF_ALL! compile-fail checks across 11 suites
    echo ============================================
    exit /b 0
) else (
    exit /b 1
)

REM ============================================================
REM  gxx_case subroutine -- args: SOURCE OUT_NAME STD DEFINE LABEL
REM  Builds SOURCE with GCC and runs it; sets GXX_RC (0 = pass).
REM ============================================================
:gxx_case
set "GXX_RC=1"
g++ -std=%~3 -Wall -O2 -I../include %~4 -o "%~2" "%~1" >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error - %~5
    type _err.tmp 2>nul
    exit /b 0
)
"%CD%\%~2" >nul 2>&1
if errorlevel 1 (
    echo   [FAILED] Tests failed - %~5
    exit /b 0
)
echo   [PASS] %~5
set "GXX_RC=0"
exit /b 0

REM ============================================================
REM  ws_build subroutine -- args: EXTRA_DEFINE HEADER
REM  Builds and runs test_weak_semantics with MSVC and GCC for one
REM  header; a failure is counted once per compiler.
REM ============================================================
:ws_build
set "WS_EXTRA=%~1"
cl -nologo -W4 -EHsc -utf-8 -O2 %WS_EXTRA% ..\tests\test_weak_semantics.cpp -I..\include -Fetest_weak_semantics_msvc.exe >nul 2>_err.tmp
if errorlevel 1 (
    echo   [FAILED] Compile error - MSVC / test_weak_semantics / %~2
    type _err.tmp 2>nul
    set /a WS_FAIL+=1
    goto :ws_gcc
)
"%CD%\test_weak_semantics_msvc.exe" >nul 2>&1
if errorlevel 1 (
    echo   [FAILED] Tests failed - MSVC / test_weak_semantics / %~2
    set /a WS_FAIL+=1
    goto :ws_gcc
)
echo   [PASS] MSVC / test_weak_semantics / %~2 - !T_WEAK!/!T_WEAK!

:ws_gcc
call :gxx_case ../tests/test_weak_semantics.cpp test_weak_semantics_gcc.exe c++11 "%WS_EXTRA%" "GCC / test_weak_semantics / %~2 - !T_WEAK!/!T_WEAK!"
set /a WS_FAIL+=GXX_RC
exit /b 0

REM ============================================================
REM  cf_build subroutine -- args: CASE EXTRA_DEFINE HEADER
REM  Compiles one compile_fail case against both compilers.
REM ============================================================
:cf_build
set "CF_EXTRA=%~2"
cl -nologo -W4 -EHsc -utf-8 -O2 -c %CF_EXTRA% -I..\include -Fo_cf_msvc.obj ..\tests\compile_fail\%~1.cpp >_cf.tmp 2>&1
call :cf_verdict !errorlevel! MSVC %~1 %~3 "!CF_MSVC_ANCHOR!"
g++ -std=c++11 -Wall -O2 -c %CF_EXTRA% -I../include -o _cf_gcc.o ../tests/compile_fail/%~1.cpp >_cf.tmp 2>&1
call :cf_verdict !errorlevel! GCC %~1 %~3 "!CF_GCC_ANCHOR!"
exit /b 0

REM ============================================================
REM  cf_verdict subroutine -- args: RC COMPILER CASE HEADER ANCHOR
REM  PASS only when the compile failed AND the error sits on the
REM  anchored line; anything else is reported with its real output.
REM ============================================================
:cf_verdict
if "%~1"=="0" goto :cf_compiles
findstr /r /c:"%~5" _cf.tmp >nul 2>&1
if errorlevel 1 goto :cf_wrong
echo   [PASS] %~2 / %~3 / %~4 - rejected
set /a CF_PASS+=1
exit /b 0

:cf_wrong
echo   [FAILED] %~2 / %~3 / %~4 - rejected for the wrong reason:
type _cf.tmp
set /a CF_FAIL+=1
exit /b 0

:cf_compiles
echo   [FAILED] %~2 / %~3 / %~4 - still compiles
set /a CF_FAIL+=1
exit /b 0
