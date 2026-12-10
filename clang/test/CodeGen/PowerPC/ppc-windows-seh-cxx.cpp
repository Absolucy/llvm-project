// RUN: %clang_cc1 -triple powerpcle-pc-windows-msvc -fms-extensions -O2 -emit-llvm -o - %s | FileCheck %s

// CHECK-DAG: @"??_R0?AVDerived@@@8" = linkonce_odr global
// CHECK-DAG: @"??_R4Derived@@6B@" = linkonce_odr constant
// CHECK-DAG: @"??_7Derived@@6B@" = alias ptr

extern "C" {
int risky(int *p);
int filter_fn(unsigned long code, int v);
void cleanup_fn(int abnormal, int *v);
unsigned __gregister_get(unsigned const regnum);

// CHECK-LABEL: define dso_local i32 @get_teb()
// CHECK: call i32 @llvm.read_volatile_register.i32(metadata !{{[0-9]+}})
unsigned get_teb() {
  return __gregister_get(13);
}

// CHECK-LABEL: define dso_local i32 @seh_except(ptr noundef %p)
// CHECK-SAME: personality ptr @__C_specific_handler
// CHECK: call void (...) @llvm.localescape(ptr nonnull %local)
// CHECK: invoke i32 @risky(
// CHECK: catchpad within {{.*}} [ptr @"?filt$0@0@seh_except@@"]
// CHECK: call i32 @llvm.eh.exceptioncode(
int seh_except(int *p) {
  int local = 7;
  int res = 0;
  __try {
    res = risky(p);
  } __except (filter_fn(_exception_code(), local)) {
    res = local + (int)_exception_code();
  }
  return res;
}

// CHECK-LABEL: define dso_local i32 @seh_finally(ptr noundef %p)
// CHECK-SAME: personality ptr @__C_specific_handler
// CHECK: cleanuppad within none []
// CHECK: cleanupret from {{.*}} unwind to caller
int seh_finally(int *p) {
  int local = 11;
  int res = 0;
  __try {
    res = risky(p);
  } __finally {
    cleanup_fn(_abnormal_termination(), &local);
  }
  return res;
}
} // extern "C"

// Verify Microsoft 32-bit C++ ABI name mangling (QAA/UAA/UBAH, no 64-bit E)
// and RTTI descriptors on powerpcle-pc-windows-msvc.
class Base {
public:
  int x;
  Base(int v) : x(v) {}
  virtual ~Base() {}
  virtual int get() const { return x; }
};

class Derived : public Base {
public:
  int y;
  Derived(int a, int b) : Base(a), y(b) {}
  int get() const override { return x + y; }
};

// CHECK-DAG: define dso_local noundef i32 @"?call_virt@@YAHPAVBase@@@Z"(ptr noundef %b)
// CHECK-DAG: define linkonce_odr dso_local noundef i32 @"?get@Derived@@UBAHXZ"(
int call_virt(Base *b) { return b->get(); }
void anchor_derived(Derived *d) { (void)d->get(); }
Derived make_derived(int a, int b) { return Derived(a, b); }
