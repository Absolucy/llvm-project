// RUN: %clang_cc1 -triple powerpcle-pc-windows-msvc -target-cpu 603 -fms-extensions -dM -E %s | FileCheck %s --check-prefix=MACROS
// RUN: %clang_cc1 -triple powerpcle-pc-windows-msvc -target-cpu 603 -fms-extensions -emit-llvm -o - %s | FileCheck %s --check-prefix=IR

// MACROS-DAG: #define _LITTLE_ENDIAN 1
// MACROS-DAG: #define _M_PPC 603
// MACROS-DAG: #define _WIN32 1
// MACROS-DAG: #define __SIZEOF_LONG_DOUBLE__ 8

#include <stdarg.h>

#pragma comment(lib, "ntoskrnl")

_Static_assert(sizeof(long double) == 8, "long double must be 64-bit IEEE double");
_Static_assert((char)-1 < 0, "char must be signed by default on Windows MSVC");

typedef union {
  struct {
    unsigned long LowPart;
    long HighPart;
  };
  long long QuadPart;
} LARGE_INTEGER;

// IR: target datalayout = "e-m:w-p:32:32-Fi32-i64:64-n32-S128"
// IR: target triple = "powerpcle-pc-windows-msvc"

// IR-LABEL: define dso_local void @RetLarge(ptr dead_on_unwind noalias writable sret(%union.LARGE_INTEGER) align 8 %agg.result, i32 noundef %x)
LARGE_INTEGER __stdcall RetLarge(int x) {
  LARGE_INTEGER li;
  li.LowPart = (unsigned long)x;
  li.HighPart = x >> 31;
  return li;
}

// IR-LABEL: define dso_local i64 @PassLarge(i32 noundef %a, ptr noundef byval(%union.LARGE_INTEGER) align 8 %li)
long long PassLarge(int a, LARGE_INTEGER li) {
  return li.QuadPart + a;
}

// IR-LABEL: define dso_local i64 @VarArgI64(i32 noundef %n, ...)
long long VarArgI64(int n, ...) {
  va_list ap;
  va_start(ap, n);
  long long v = va_arg(ap, long long);
  va_end(ap);
  return v + n;
}

// IR: !llvm.linker.options = !{![[LIB:[0-9]+]]}
// IR: ![[LIB]] = !{!"/DEFAULTLIB:ntoskrnl.lib"}
