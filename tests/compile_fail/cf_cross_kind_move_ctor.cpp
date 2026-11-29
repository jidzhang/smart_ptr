// Compile-fail check: weak -> strong move through a base_ptr view steals a counter (ctor); must not compile.

#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif
using namespace smart_ptr;
struct T { int v; }; typedef base_ptr<T, true, std_mem_mgr<T> > strong_base;
void probe(strong_base& bp, weak_ptr<T>& wp) {
    strong_base steal(std::move(wp));
}
