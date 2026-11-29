// Compile-fail check: a weak_ptr seen through its base view must not be able to take a raw pointer (it would be dropped, not owned).

#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif
using namespace smart_ptr;
struct T { int v; };
void probe(base_ptr<T, false, std_mem_mgr<T> >& wb) {
    wb.reset(new T());
}
