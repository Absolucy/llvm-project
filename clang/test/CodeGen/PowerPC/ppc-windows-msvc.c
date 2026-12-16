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

typedef struct {
  long cx;
  long cy;
} SIZEL;

typedef struct {
  int a;
  int b;
  int c;
} S12;

typedef struct {
  short x;
  short y;
} COORD;

// IR-LABEL: define dso_local i64 @PassLarge(i32 noundef %a, ptr noundef byval(%union.LARGE_INTEGER) align 8 %li)
long long PassLarge(int a, LARGE_INTEGER li) {
  return li.QuadPart + a;
}

// 4-byte-aligned structs >= 8 bytes must still use align 8 in the PSA/GPRs.
// IR-LABEL: define dso_local i32 @PassSizel(i32 noundef %a, ptr noundef byval(%struct.SIZEL) align 8 %sz, i32 noundef %fmt)
int PassSizel(int a, SIZEL sz, int fmt) {
  return a + (int)sz.cx + (int)sz.cy + fmt;
}

// IR-LABEL: define dso_local i32 @PassS12(i32 noundef %a, ptr noundef byval(%struct.S12) align 8 %s, i32 noundef %tail)
int PassS12(int a, S12 s, int tail) {
  return a + s.a + s.b + s.c + tail;
}

// Structs < 8 bytes stay 4-byte aligned.
// IR-LABEL: define dso_local i32 @PassCoord(i32 noundef %a, ptr noundef byval(%struct.COORD) align 4 %c)
int PassCoord(int a, COORD c) {
  return a + c.x + c.y;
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
