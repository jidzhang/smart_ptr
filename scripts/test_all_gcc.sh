#!/bin/bash

cd "$(dirname "$0")"

echo "============================================"
echo "smart_ptr Full Test Suite (GCC)"
echo "============================================"
echo ""

PASS=0
FAIL=0
ERRTMP="$PWD/_err.tmp"

# Per-suite test counts; single source for the [PASS] lines and the totals
# in the summary, so the two cannot drift apart.
T_ST=17
T_MT=41
T_COM=5
T_RACE=5
T_TS=8
T_DISPOSE=7
T_CXX98=17
T_WEAK=28

# Print the captured compiler output indented, so failures show the real cause
show_err() {
    sed 's/^/    /' "$ERRTMP" 2> /dev/null
}

# gcc_case SRC OUT STD DEFINE LABEL: build with g++ and run; RC is 0 on success.
gcc_case() {
    RC=1
    g++ -std="$3" -Wall -O2 -I../include $4 -o "$2" "$1" > /dev/null 2> "$ERRTMP"
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Compile error - $5"
        show_err
        return
    fi
    "$PWD/$2" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Tests failed - $5"
        return
    fi
    echo "  [PASS] $5"
    RC=0
}

# Remove stale artifacts; a binary still running (or held by an antivirus
# scan) cannot be overwritten and would make the matching compile step
# fail spuriously -- same hardening test_all.bat applies.
rm -f test_*.exe *.obj *.o *.pdb *.ilk _err.tmp 2> /dev/null

# Detect platform
OS="$(uname -s)"
if [[ "$OS" == MINGW* || "$OS" == CYGWIN* || "$OS" == MSYS* ]]; then
    ON_WINDOWS=1
else
    ON_WINDOWS=0
fi

# Total number of suites (always 8; test_com is skipped on non-Windows)
TOTAL_SUITES=8

# --------------------------------------------
# GCC Tests
# --------------------------------------------
echo "=== GCC Tests ==="
echo ""

echo "[1/8] smart_ptr.h (GCC)..."
g++ -std=c++11 -Wall -O2 -I../include -o test_comprehensive_gcc.exe ../tests/test_comprehensive.cpp > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] Compile error"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_comprehensive_gcc.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Tests failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] $T_ST/$T_ST"
        PASS=$((PASS+1))
    fi
fi

echo "[2/8] smart_ptr_mt.h (GCC)..."
g++ -std=c++11 -Wall -O2 -I../include -o test_comprehensive_mt_gcc.exe ../tests/test_comprehensive_mt.cpp > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] Compile error"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_comprehensive_mt_gcc.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Tests failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] $T_MT/$T_MT"
        PASS=$((PASS+1))
    fi
fi

if [ $ON_WINDOWS -eq 1 ]; then
    echo "[3/8] test_com.cpp (GCC)..."
    g++ -std=c++11 -Wall -O2 -I../include -DUNICODE -D_UNICODE -o test_com_gcc.exe ../tests/test_com.cpp > /dev/null 2> "$ERRTMP"
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Compile error"
        show_err
        FAIL=$((FAIL+1))
    else
        "$PWD/test_com_gcc.exe" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            echo "  [FAILED] Tests failed"
            FAIL=$((FAIL+1))
        else
            echo "  [PASS] $T_COM/$T_COM"
            PASS=$((PASS+1))
        fi
    fi
else
    echo "[3/8] test_com.cpp (GCC)..."
    echo "  [SKIP] Windows-only (requires windows.h)"
fi

# --------------------------------------------
# Race Condition Stress Test
# --------------------------------------------
echo ""
echo "=== Race Condition ==="
echo ""

echo "[4/8] stress test (GCC)..."
g++ -O2 -std=c++11 -I../include -o test_race_gcc.exe ../tests/test_race_condition.cpp -pthread > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] GCC compile error"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_race_gcc.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] GCC race test failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] GCC"
        PASS=$((PASS+1))
    fi
fi

# --------------------------------------------
# Thread Safety Stress Test
# --------------------------------------------
echo ""
echo "=== Thread Safety ==="
echo ""

echo "[5/8] thread safety (GCC)..."
g++ -O2 -std=c++11 -I../include -o test_thread_safety_gcc.exe ../tests/test_thread_safety.cpp -pthread > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] GCC compile error"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_thread_safety_gcc.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] GCC thread safety test failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] GCC"
        PASS=$((PASS+1))
    fi
fi

# --------------------------------------------
# Dispose Semantics (type-erased deleter regression)
# --------------------------------------------
echo ""
echo "=== Dispose Semantics ==="
echo ""

# Warning gate: this file must stay clean under -Wall -Wextra -Werror.
# No -O2 here: GCC -O2 inlining analysis emits unrelated use-after-free
# false positives.
echo "[6/8] dispose semantics (GCC, -Werror gate)..."
g++ -std=c++11 -Wall -Wextra -Werror -I../include -o test_dispose_semantics_gcc.exe ../tests/test_dispose_semantics.cpp > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] GCC compile error (warning gate)"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_dispose_semantics_gcc.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] GCC dispose test failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] $T_DISPOSE/$T_DISPOSE"
        PASS=$((PASS+1))
    fi
fi

# --------------------------------------------
# C++98 Mode Check
# --------------------------------------------
echo ""
echo "=== C++98 Mode ==="
echo ""

# MSVC VS2015+ always takes the C++11 code path (_MSC_VER >= 1900), even
# under /std:c++03, so GCC is the only toolchain that exercises the real
# C++98 branch here. Only the move tests compile to stubs in this mode;
# the cast tests run for real.
echo "[7/8] C++98 mode check (GCC)..."
g++ -std=c++98 -Wall -O2 -I../include -o test_comprehensive_cxx98.exe ../tests/test_comprehensive.cpp > /dev/null 2> "$ERRTMP"
if [ $? -ne 0 ]; then
    echo "  [FAILED] Compile error"
    show_err
    FAIL=$((FAIL+1))
else
    "$PWD/test_comprehensive_cxx98.exe" > /dev/null 2>&1
    if [ $? -ne 0 ]; then
        echo "  [FAILED] Tests failed"
        FAIL=$((FAIL+1))
    else
        echo "  [PASS] $T_CXX98/$T_CXX98 (C++98 mode)"
        PASS=$((PASS+1))
    fi
fi

# weak_ptr truthiness has its own C++03 branch (safe bool); cover it with
# both headers in real C++98 mode. Counted inside suite 7.
W98_FAIL=0
for EXTRA in "" "-DSMART_PTR_TEST_MT=1"; do
    gcc_case ../tests/test_weak_truth_cxx98.cpp test_weak_truth_gcc.exe c++98 "$EXTRA" \
        "weak_ptr truth in C++98 mode $EXTRA"
    W98_FAIL=$((W98_FAIL+RC))
done
if [ $W98_FAIL -ne 0 ]; then
    FAIL=$((FAIL+1))
fi

# --------------------------------------------
# Weak Semantics + Compile-Fail Checks
# --------------------------------------------
echo ""
echo "=== Weak Semantics + Compile-Fail ==="
echo ""

# Every compile_fail case keeps its offending statement on line 11; the
# compiler error must be anchored there, so an unrelated failure (bad
# include, syntax error) cannot pass for the intended rejection.
# cf_verdict NAME HEADER: PASS only when the last g++ failed AND its output
# names the case file's line 11 (the template error itself is reported inside
# the header, with the case file's line 11 as "required from here"). The exit
# code is checked first, and the anchor is tied to the case file name, so a
# successful compile or a diagnostic elsewhere can never pass.
cf_verdict() {
    if [ $CF_RC -eq 0 ]; then
        echo "  [FAILED] GCC / $1 / $2 - still compiles"
        CF_FAIL=$((CF_FAIL+1))
    elif grep -q "cf_[a-z_]*\.cpp:11:" "$ERRTMP" 2> /dev/null; then
        echo "  [PASS] GCC / $1 / $2 - rejected"
        CF_PASS=$((CF_PASS+1))
    else
        echo "  [FAILED] GCC / $1 / $2 - rejected for the wrong reason:"
        show_err
        CF_FAIL=$((CF_FAIL+1))
    fi
}

echo "[8/8] weak semantics + compile-fail checks (GCC)..."
WS_FAIL=0
CF_PASS=0
CF_FAIL=0

for HEADER in smart_ptr.h smart_ptr_mt.h; do
    if [ "$HEADER" = "smart_ptr_mt.h" ]; then
        EXTRA="-DSMART_PTR_TEST_MT=1"
    else
        EXTRA=""
    fi
    gcc_case ../tests/test_weak_semantics.cpp test_weak_semantics_gcc.exe c++11 "$EXTRA" \
        "GCC / test_weak_semantics / $HEADER - $T_WEAK/$T_WEAK"
    WS_FAIL=$((WS_FAIL+RC))
    for SRC in ../tests/compile_fail/cf_*.cpp; do
        CASE=$(basename "$SRC" .cpp)
        g++ -std=c++11 -Wall -O2 -c -I../include $EXTRA -o _cf_gcc.o ../tests/compile_fail/$CASE.cpp > "$ERRTMP" 2>&1
        CF_RC=$?
        cf_verdict "$CASE" "$HEADER"
    done
done
rm -f _cf_gcc.o
# one check per case file and header
T_CF=$(ls ../tests/compile_fail/cf_*.cpp | wc -l)

if [ $WS_FAIL -eq 0 ] && [ $CF_FAIL -eq 0 ]; then
    PASS=$((PASS+1))
else
    FAIL=$((FAIL+1))
fi

# --------------------------------------------
# Summary
# --------------------------------------------
echo ""
echo "============================================"
if [ $ON_WINDOWS -eq 1 ]; then
    echo "Results: $PASS/$TOTAL_SUITES suites passed, $FAIL/$TOTAL_SUITES failed"
else
    SKIPPED=$((TOTAL_SUITES - PASS - FAIL))
    echo "Results: $PASS/$TOTAL_SUITES suites passed, $FAIL/$TOTAL_SUITES failed ($SKIPPED skipped)"
fi
echo "============================================"

rm -f "$ERRTMP"

if [ $FAIL -eq 0 ]; then
    echo ""
    echo "  smart_ptr.h:        $T_ST tests (GCC)"
    echo "  smart_ptr_mt.h:     $T_MT tests (GCC)"
    if [ $ON_WINDOWS -eq 1 ]; then
        echo "  test_com.cpp:        $T_COM tests (GCC)"
    else
        echo "  test_com.cpp:        SKIPPED (Windows-only)"
    fi
    echo "  race condition:      $T_RACE tests (GCC)"
    echo "  thread safety:       $T_TS tests (GCC)"
    echo "  dispose semantics:   $T_DISPOSE tests (GCC, -Werror gate)"
    echo "  C++98 mode (ST):    $T_CXX98 tests (GCC)"
    echo "  weak semantics:      $T_WEAK tests x2 headers (GCC)"
    echo "  compile-fail:       $((T_CF*2)) checks rejected as intended (GCC)"
    echo ""
    if [ $ON_WINDOWS -eq 1 ]; then
        echo "  Total: $((T_ST+T_MT+T_COM+T_RACE+T_TS+T_DISPOSE+T_CXX98+T_WEAK*2)) tests + $((T_CF*2)) compile-fail checks across $TOTAL_SUITES suites"
    else
        echo "  Total: $((T_ST+T_MT+T_RACE+T_TS+T_DISPOSE+T_CXX98+T_WEAK*2)) tests + $((T_CF*2)) compile-fail checks across $((TOTAL_SUITES-1)) suites (1 skipped)"
    fi
    echo "============================================"
    exit 0
else
    exit 1
fi
