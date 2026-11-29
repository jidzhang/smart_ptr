// Regression for the weak_ptr / base_ptr reference-kind fixes:
//   - same-kind moves through the wrappers still work
//   - weak_ptr::reset() / reset(const base_ptr&) still work
//   - a strong pointer built from an expired weak pointer stays empty
// Build twice per compiler: once as is (ST header), once with
// -DSMART_PTR_HEADER=smart_ptr_mt.h (MT header).
// The compile-fail half of the coverage lives in tests/compile_fail/.
#include <stdio.h>
#include <utility>
#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif

using namespace smart_ptr;

static int pass_count = 0;
static int fail_count = 0;

static void check(bool ok, const char* name)
{
    if (ok)
    {
        ++pass_count;
        printf("  [PASS] %s\n", name);
    }
    else
    {
        ++fail_count;
        printf("  [FAIL] %s\n", name);
    }
}

struct Base { int v; };
struct Derived : Base { };

int main()
{
    // same-kind moves through the wrappers
    shared_ptr<Derived> sp(new Derived());
    sp->v = 1;
    weak_ptr<Derived> wp(sp);
    weak_ptr<Derived> wp2(std::move(wp));
    shared_ptr<Derived> sp2(std::move(sp));
    check(wp2.expired() == false && sp2 && sp2->v == 1, "same-kind move keeps the object alive");
    check(!sp && wp.expired(), "moved-from wrappers are empty");
    check(sp2.use_count() == 1, "moved strong pointer owns exactly one reference");

    // weak_ptr::reset() and reset(const base_ptr&)
    wp2.reset();
    check(wp2.expired(), "weak_ptr::reset() releases the reference");
    wp2.reset(sp2);
    check(!wp2.expired(), "weak_ptr::reset(sp) re-locks the object");
    wp2.reset();
    check(wp2.expired(), "weak_ptr::reset() releases again");

    // cross-type upcast through copy and reset
    weak_ptr<Base> wb(sp2);
    weak_ptr<Base> wb2;
    wb2.reset(sp2);
    check(!wb.expired() && !wb2.expired(), "weak_ptr upcast copy and reset");
    wb2.reset(wb2);
    check(!wb2.expired(), "weak_ptr::reset(self) keeps the reference");

    // strong from expired weak: must come out empty, never a stale pointer
    weak_ptr<Base> wexp(sp2);
    sp2.reset();
    check(wexp.expired(), "weak pointer expires with the object");
    shared_ptr<Base> fromExpired(wexp);
    shared_ptr<Base> fromExpired2;
    fromExpired2.reset(wexp);
    check(!fromExpired && !fromExpired2, "strong from expired weak is empty");
    check(fromExpired.get() == 0 && fromExpired2.get() == 0, "strong from expired weak holds a null pointer");

    // strong from moved-from weak
    weak_ptr<Base> wmoved(std::move(wexp));
    shared_ptr<Base> fromMoved(wmoved);
    check(!fromMoved, "strong from moved-from weak is empty");

    printf("\nweak semantics: %d passed, %d failed\n", pass_count, fail_count);
    fflush(stdout);
    return fail_count == 0 ? 0 : 1;
}
