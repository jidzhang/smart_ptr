// C++98-only coverage of weak_ptr truthiness and null handling.
//
// The C++11 tests cover operator bool; this file exercises the C++03 branch
// of the same code (the safe-bool conversion through a member pointer) plus
// reset(0), which used to bind to the base reset(T* p = 0). It must stay
// free of C++11 so that the cpp98 tier of scripts\test_matrix.bat can build
// it with VS2005/2008/2010; build once as is (ST header) and once with
// -DSMART_PTR_TEST_MT=1 (MT header).
#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif
#include <stdio.h>

using namespace smart_ptr;

// Reports the failing check's line and aborts the run; C++98 only.
#define CHECK(cond) \
    do { \
        if (!(cond)) { \
            printf("  [FAIL] %s(%d): %s\n", __FILE__, __LINE__, #cond); \
            return 1; \
        } \
    } while (0)

int main()
{
    {
        shared_ptr<int> sp(new int(1));
        weak_ptr<int> wp(sp);

        // alive: the safe-bool conversion, operator! and the null comparisons agree
        CHECK(wp);
        CHECK(!(!wp));
        CHECK(!(wp == 0));
        CHECK(wp != 0);

        // reset(0) only releases
        wp.reset(0);
        CHECK(!wp);
        CHECK(!(wp != 0));

        // re-lock, then the object dies
        wp.reset(sp);
        CHECK(wp);
        sp.reset();
        CHECK(!wp);
        CHECK(wp == 0);

        // empty default construction
        weak_ptr<int> empty;
        CHECK(!empty);
        CHECK(!(empty != 0));
    }
    printf("weak_ptr C++98 truth: all checks passed\n");
    return 0;
}
