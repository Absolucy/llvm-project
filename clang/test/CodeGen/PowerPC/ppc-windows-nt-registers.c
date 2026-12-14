// RUN: %clang_cc1 -triple powerpcle-pc-windows-msvc -target-cpu 603 -fno-builtin -O2 -S -o - %s | FileCheck %s
// RUN: %clang_cc1 -triple powerpcle-linux-gnu -O2 -emit-llvm -o - %s | FileCheck %s --check-prefix=ELF

struct Thread *__builtin_get_gpr13(void);
struct Processor *__builtin_get_sprg1(void);
unsigned long __builtin_get_pvr(void);
unsigned long __builtin_get_msr(void);
void __builtin_set_msr(unsigned long);
void __builtin_isync(void);

// CHECK-LABEL: ..thread:
// CHECK: mr 3, 13
// ELF: call ptr @__builtin_get_gpr13()
struct Thread *thread(void) { return __builtin_get_gpr13(); }

// CHECK-LABEL: ..processor:
// CHECK: mfspr 3, 273
// ELF: call ptr @__builtin_get_sprg1()
struct Processor *processor(void) { return __builtin_get_sprg1(); }

// CHECK-LABEL: ..version:
// CHECK: mfpvr 3
// ELF: call i32 @__builtin_get_pvr()
unsigned long version(void) { return __builtin_get_pvr(); }

// A write may change the value returned by a subsequent MSR read.
// CHECK-LABEL: ..change_state:
// CHECK: mfmsr
// CHECK: mtmsr
// CHECK: isync
// CHECK: mfmsr
// CHECK: xor
// ELF: call i32 @__builtin_get_msr()
// ELF: call void @__builtin_set_msr(
// ELF: call void @__builtin_isync()
unsigned long change_state(unsigned long value) {
  unsigned long before = __builtin_get_msr();
  __builtin_set_msr(value);
  __builtin_isync();
  return before ^ __builtin_get_msr();
}
