; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 < %s | FileCheck %s --check-prefix=ASM
; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 -filetype=obj %s -o %t.obj
; RUN: llvm-readobj --file-header --sections --relocations --symbols %t.obj | FileCheck %s --check-prefix=OBJ

%struct.LargeInt = type { i64 }
%struct.Sizel = type { i32, i32 }
%struct.S12 = type { i32, i32, i32 }

@g_var = global i32 42, align 4
@g_imp = external dllimport global i32, align 4

declare dllimport void @ImpFn(i32)
declare i32 @ExtFn(i32, i64)
declare void @TakeLarge(i32, ptr byval(%struct.LargeInt) align 8, i32)
declare void @TakeSizel(i32, ptr byval(%struct.Sizel) align 4, i32)
declare void @TakeS12(i32, ptr byval(%struct.S12) align 8, i32)

define internal i32 @LocalHelper(i32 %x) {
entry:
  %v = load i32, ptr @g_var, align 4
  %r = add i32 %x, %v
  ret i32 %r
}

; Direct local call (no NOP), external call (BL_NOP + IFGLUE), dllimport call
; (indirect via __imp_ + 8-byte descriptor), indirect call, and 8-byte aligned
; i64/byval arguments.
define i32 @TestEntry(i32 %a, i64 %b, ptr %fp) {
entry:
  call void @ImpFn(i32 %a)
  %r1 = call i32 @ExtFn(i32 %a, i64 %b)
  %r2 = call i32 @LocalHelper(i32 %a)
  %r3 = call i32 %fp(i32 %a)
  %slot = alloca %struct.LargeInt, align 8
  store i64 %b, ptr %slot, align 8
  call void @TakeLarge(i32 1, ptr byval(%struct.LargeInt) align 8 %slot, i32 2)
  %impv = load i32, ptr @g_imp, align 4
  %s1 = add i32 %r1, %r2
  %s2 = add i32 %s1, %r3
  %s3 = add i32 %s2, %impv
  ret i32 %s3
}

; Verify sret return for 8-byte aggregate (no env ptr, r3 = sret, r4 = x).
define void @RetLarge(ptr noalias sret(%struct.LargeInt) align 8 %agg, i32 %x) {
entry:
  %ext = sext i32 %x to i64
  store i64 %ext, ptr %agg, align 8
  ret void
}

; Verify 64-bit integer split alignment: a in r3, r4 skipped, b in (r5, r6).
define i64 @AddI64(i32 %a, i64 %b) {
entry:
  %a64 = zext i32 %a to i64
  %res = add i64 %a64, %b
  ret i64 %res
}

; Verify double alignment and return in f1.
define double @AddF64(i32 %a, double %b) {
entry:
  %af = sitofp i32 %a to double
  %res = fadd double %af, %b
  ret double %res
}

; Verify 8-byte 4-byte-aligned byval (e.g., SIZEL/POINT) skips r4 -> r5:r6,
; with trailing i32 in r7.
define i32 @CallSizel(i32 %a, ptr %p, i32 %fmt) {
entry:
  call void @TakeSizel(i32 %a, ptr byval(%struct.Sizel) align 4 %p, i32 %fmt)
  ret i32 0
}

; Verify 12-byte byval skips r4 -> r5:r6:r7 and places trailing i32 in r8
; (not r9), matching _ALIGNIT + _INTSIZEOF.
define i32 @SumS12(i32 %a, ptr byval(%struct.S12) align 8 %s, i32 %tail) {
entry:
  %p0 = getelementptr inbounds %struct.S12, ptr %s, i32 0, i32 0
  %v0 = load i32, ptr %p0, align 4
  %p2 = getelementptr inbounds %struct.S12, ptr %s, i32 0, i32 2
  %v2 = load i32, ptr %p2, align 4
  %t1 = add i32 %a, %v0
  %t2 = add i32 %t1, %v2
  %t3 = add i32 %t2, %tail
  ret i32 %t3
}

define void @CallS12(i32 %a, ptr %p, i32 %tail) {
entry:
  call void @TakeS12(i32 %a, ptr byval(%struct.S12) align 8 %p, i32 %tail)
  ret void
}

; Verify misaligned multi-byte loads/stores are NOT emitted on Windows NT PPC
; (32-bit PowerPC MSR_LE=1 traps with an Alignment Exception on unaligned
; halfword/word accesses).
define void @StoreUnalignedBytes(ptr %p) {
entry:
  %p1 = getelementptr inbounds i8, ptr %p, i32 1
  store i8 1, ptr %p1, align 1
  %p2 = getelementptr inbounds i8, ptr %p, i32 2
  store i8 2, ptr %p2, align 1
  %p3 = getelementptr inbounds i8, ptr %p, i32 3
  store i8 3, ptr %p3, align 1
  %p4 = getelementptr inbounds i8, ptr %p, i32 4
  store i8 4, ptr %p4, align 1
  ret void
}

declare i32 @UseBuf(ptr)

; Verify dynamic alloca functions spill CSRs via r1 in the prologue (for
; RtlVirtualUnwind) but restore CSRs via the frame pointer r31 in the epilogue
; since dynamic stack allocation moves r1 below the fixed frame.
define i32 @DynamicAllocaCSR(i32 %n, i32 %keep) {
entry:
  %buf = alloca i8, i32 %n, align 16
  %r = call i32 @UseBuf(ptr %buf)
  %sum = add i32 %r, %keep
  ret i32 %sum
}

; ASM-LABEL: .section .rdata,"dr"
; ASM: TestEntry:
; ASM-NEXT: .long ..TestEntry
; ASM-NEXT: .long .toc
; ASM-LABEL: ..TestEntry:
; ASM: lwz {{[0-9]+}}, __imp_ImpFn@toc(2)
; ASM: stw 2, 20(1)
; ASM: bctrl
; ASM-NEXT: lwz 2, 20(1)
; ASM: bl ..ExtFn
; ASM-NEXT: nop
; ASM: bl ..LocalHelper
; ASM-NOT: nop
; ASM: bl ..TakeLarge
; ASM-NEXT: nop
; ASM: lwz {{[0-9]+}}, __imp_g_imp@toc(2)
; ASM: .section .pdata,"dr"
; ASM: .long ..TestEntry
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long 0
; ASM-NEXT: .long 0
; ASM-NEXT: .long .Ltmp

; ASM-LABEL: ..RetLarge:
; ASM: stw 4, 0(3)
; ASM: srawi {{[0-9]+}}, 4, 31
; ASM: stw {{[0-9]+}}, 4(3)
; ASM: blr

; ASM-LABEL: ..AddI64:
; ASM: addc 3, 3, 5
; ASM: addze 4, 6
; ASM: blr

; ASM-LABEL: ..CallSizel:
; ASM-DAG: mr 7, 5
; ASM-DAG: lwz 5, 0(4)
; ASM-DAG: lwz 6, 4(4)
; ASM: bl ..TakeSizel
; ASM-NEXT: nop

; ASM-LABEL: ..SumS12:
; ASM-DAG: add 3, 3, 5
; ASM-DAG: add 3, 3, 7
; ASM-DAG: add 3, 3, 8
; ASM-DAG: stw 5, 32(1)
; ASM-DAG: stw 6, 36(1)
; ASM-DAG: stw 7, 40(1)
; ASM: blr

; ASM-LABEL: ..CallS12:
; ASM-DAG: mr 8, 5
; ASM-DAG: lwz 5, 0(4)
; ASM-DAG: lwz 6, 4(4)
; ASM-DAG: lwz 7, 8(4)
; ASM: bl ..TakeS12
; ASM-NEXT: nop

; ASM-LABEL: ..StoreUnalignedBytes:
; ASM-NOT: stw
; ASM-NOT: sth
; ASM: stb
; ASM: stb
; ASM: stb
; ASM: stb
; ASM: blr

; ASM-LABEL: ..DynamicAllocaCSR:
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: stw 30, {{[0-9]+}}(1)
; ASM: bl ..UseBuf
; ASM-NEXT: nop
; ASM: lwz 30, {{[0-9]+}}(31)
; ASM: blr

; OBJ: Format: COFF-PowerPC
; OBJ: Arch: powerpcle
; OBJ: Machine: IMAGE_FILE_MACHINE_POWERPC (0x1F0)
; OBJ: Relocations [
; OBJ: Section (1) .text {
; OBJ: IMAGE_REL_PPC_TOCREL16 __imp_ImpFn
; OBJ: IMAGE_REL_PPC_REL24 ..ExtFn
; OBJ: IMAGE_REL_PPC_IFGLUE ..ExtFn
; OBJ: IMAGE_REL_PPC_REL24 ..TakeLarge
; OBJ: IMAGE_REL_PPC_IFGLUE ..TakeLarge
; OBJ: IMAGE_REL_PPC_TOCREL16 __imp_g_imp
; OBJ: Section ({{[0-9]+}}) .rdata {
; OBJ: IMAGE_REL_PPC_ADDR32 ..LocalHelper
; OBJ: IMAGE_REL_PPC_ADDR32 .toc
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestEntry
; OBJ: IMAGE_REL_PPC_ADDR32 .toc
; OBJ: Section ({{[0-9]+}}) .pdata {
; OBJ: IMAGE_REL_PPC_ADDR32 ..LocalHelper
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestEntry
