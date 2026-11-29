// Regression for the weak_ptr / base_ptr / unique_ptr safety fixes:
//   - same-kind moves through the wrappers still work
//   - weak_ptr::reset() / reset(const base_ptr&) still work
//   - a strong pointer built from an expired weak pointer stays empty
//   - an expired weak_ptr tests false
//   - nullptr construction, raw reset on the owning wrappers, unique_ptr self-reset
// Build twice per compiler: once as is (ST header), once with
// -DSMART_PTR_TEST_MT=1 (MT header).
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
    fflush(stdout);
}

struct Base { int v; };
struct Derived : Base { };

struct Counted
{
    static int destroyed;
    ~Counted() { ++destroyed; }
};
int Counted::destroyed = 0;

int main()
{
    // same-kind moves through the wrappers
    shared_ptr<Derived> sp(new Derived());
    sp->v = 1;
    weak_ptr<Derived> wp(sp);
    weak_ptr<Derived> wp2(std::move(wp));
    shared_ptr<Derived> sp2(std::move(sp));
    check(!wp2.expired() && sp2 && sp2->v == 1, "same-kind move keeps the object alive");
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

    // truth of a weak_ptr means "alive": an expired weak_ptr still holds
    // the stale pointer, so testing m_ptr would report true
    shared_ptr<Base> live(new Base());
    weak_ptr<Base> wl(live);
    check((bool)wl && !(!wl), "alive weak_ptr is true");
    live.reset();
    check(!(bool)wl && !wl, "expired weak_ptr is false");
    check(((wl == 0) == !(bool)wl) && ((wl != 0) == (bool)wl),
          "weak_ptr == 0 agrees with its truth value");

    // nullptr construction (C++11 only, like std::shared_ptr / std::weak_ptr)
    shared_ptr<Base> fromNull(nullptr);
    weak_ptr<Base> weakNull(nullptr);
    check(!fromNull && !weakNull && weakNull.expired(), "nullptr construction yields empty pointers");

    // reset(0) / reset(nullptr) on a weak_ptr only releases; a real pointer
    // is rejected at compile time (see compile_fail/)
    shared_ptr<Base> keep(new Base());
    weak_ptr<Base> wr(keep);
    wr.reset(0);
    check(wr.expired() && keep.use_count() == 1, "weak_ptr::reset(0) releases the reference");
    wr.reset(keep);
    wr.reset(nullptr);
    check(wr.expired(), "weak_ptr::reset(nullptr) releases the reference");

    // the owning wrappers keep their raw-pointer reset after base_ptr's became protected
    shared_ptr<Base> owner(new Base());
    owner.reset(new Base());
    check(owner && owner.use_count() == 1, "shared_ptr::reset(new T) still works");
    shared_ptr<Base> source(new Base());
    weak_ptr<Base> watch(source);
    owner.reset(source);
    check(owner && owner.use_count() == 2, "shared_ptr::reset(const base_ptr&) still works");
    owner.reset();
    source.reset();
    check(watch.expired(), "reset target is released exactly once");
    shared_array<int> arr(new int[3]);
    arr.reset(new int[4]);
    arr[0] = 7;
    check(arr[0] == 7, "shared_array::reset(new T[]) still works");
    arr.reset();
    check(!arr, "shared_array::reset() releases the array");

    // self-reset must not destroy the pointer that is being kept
    Counted::destroyed = 0;
    {
        unique_ptr<Counted> up(new Counted());
        up.reset(up.get());
    }
    check(Counted::destroyed == 1, "unique_ptr self-reset keeps a single owner");
    {
        shared_ptr<Counted> sp1(new Counted());
        sp1.reset(sp1.get());
        check(sp1 && sp1.use_count() == 1, "shared_ptr self-reset keeps the current ownership");
    }
    check(Counted::destroyed == 2, "shared_ptr self-reset destroys the object exactly once");
    {
        shared_array<Counted> sa(new Counted[2]);
        sa.reset(sa.get());
        check(sa && sa.use_count() == 1, "shared_array self-reset keeps the current ownership");
    }
    check(Counted::destroyed == 4, "shared_array self-reset destroys the array exactly once");

    printf("\nweak semantics: %d passed, %d failed\n", pass_count, fail_count);
    fflush(stdout);
    return fail_count == 0 ? 0 : 1;
}
