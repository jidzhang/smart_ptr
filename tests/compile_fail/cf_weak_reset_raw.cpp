// Compile-fail check: weak_ptr never owns, so weak_ptr::reset(new T) must not compile (it used to leak).

#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif
using namespace smart_ptr;
struct T { int v; };
void probe(weak_ptr<T>& wp) {
    wp.reset(new T());
}
