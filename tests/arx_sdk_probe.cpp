// Compile-only probe: use the smart pointer headers with real ObjectARX SDK types.
//
// Driven by scripts\test_arx_sdk.bat, which supplies the SDK include paths,
// the SDK defines and -DSMART_PTR_TEST_MT=1 for the MT header. SDK objects
// cannot be instantiated outside AutoCAD, so nothing here ever runs; the
// point is whether the headers compile against SDK classes - in particular
// the operator-> helper that derives from T on Windows - for single and
// multiple inheritance, const views and the weak/strong conversions.
#ifdef SMART_PTR_TEST_MT
#include "smart_ptr_mt.h"
#else
#include "smart_ptr.h"
#endif
#include "rxregsvc.h"
#include "acdb.h"
#include "dbmain.h"
#include "dbents.h"
#include "dbeval.h"
#include "dbAnnotationScale.h"
#include <vector>

using namespace smart_ptr;

// single inheritance, deep SDK chain AcDbLine -> AcDbCurve -> AcDbEntity -> AcDbObject -> AcGiDrawable
void probe_entity(shared_ptr<AcDbLine> sp, weak_ptr<AcDbLine> wp)
{
    sp->setStartPoint(AcGePoint3d(0.0, 0.0, 0.0));
    AcGePoint3d pt = sp->startPoint();
    (*sp).colorIndex();
    sp->objectId();
    shared_ptr<AcDbEntity> ent = sp;          // upcast copy
    shared_ptr<AcDbObject> obj(ent);
    weak_ptr<AcDbEntity> went = ent;
    shared_ptr<AcDbEntity> locked = went.lock();
    if (sp && !went && went != 0 && !(locked == 0)) {
        locked->objectId();
    }
    ent.reset(new AcDbLine(pt, pt));
    ent.reset();
    shared_ptr<const AcDbEntity> cent = ent;
    cent->objectId();
    obj->isKindOf(AcDbObject::desc());
}

// multiple inheritance in the SDK: AcDbDatabase / AcDbEvalVariant (resbuf + AcRxObject)
// / AcDbAnnotationScale (AcDbObjectContext + AcHeapOperators)
void probe_multiple_inheritance(shared_ptr<AcDbDatabase> db,
                                shared_ptr<AcDbEvalVariant> ev,
                                shared_ptr<AcDbAnnotationScale> as)
{
    db->isKindOf(AcRxObject::desc());
    ev->isKindOf(AcRxObject::desc());
    as->isKindOf(AcRxObject::desc());
    (void)AcDbObject::cast(0);
}

// the one shape that is safe for this library to own in an ARX: a plain heap
// object of our own held in a collection (never a database-resident object)
struct MyData { int v; };
typedef std::vector<shared_ptr<MyData> > MyDataPtrs;
void probe_own_objects()
{
    MyDataPtrs v;
    v.push_back(make_shared<MyData>());
    v[0]->v = 1;
    weak_ptr<MyData> w = v[0];
    v.clear();
    if (!w) {
        return;
    }
}
