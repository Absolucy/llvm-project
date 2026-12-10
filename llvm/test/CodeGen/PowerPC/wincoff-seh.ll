; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 < %s | FileCheck %s --check-prefix=ASM
; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 -filetype=obj < %s | llvm-readobj -r - | FileCheck %s --check-prefix=OBJ

declare dso_local i32 @risky(ptr)
declare dso_local i32 @filter_fn(i32, i32)
declare dso_local void @cleanup_fn(i32, ptr)
declare dso_local i32 @__C_specific_handler(...)
declare void @llvm.localescape(...)
declare ptr @llvm.localaddress()
declare ptr @llvm.eh.recoverfp(ptr, ptr)
declare ptr @llvm.localrecover(ptr, ptr, i32 immarg)
declare i32 @llvm.eh.exceptioncode(token)

define dso_local i32 @TestExcept(ptr %p) personality ptr @__C_specific_handler {
entry:
  %local = alloca i32, align 4
  call void (...) @llvm.localescape(ptr nonnull %local)
  store i32 42, ptr %local, align 4
  %call = invoke i32 @risky(ptr %p)
          to label %cont unwind label %catch.dispatch

catch.dispatch:
  %cs = catchswitch within none [label %except.ret] unwind to caller

except.ret:
  %cp = catchpad within %cs [ptr @"?filt$0@0@TestExcept@@"]
  catchret from %cp to label %except.body

except.body:
  %code = call i32 @llvm.eh.exceptioncode(token %cp)
  %v = load i32, ptr %local, align 4
  %sum = add i32 %v, %code
  br label %cont

cont:
  %res = phi i32 [ %call, %entry ], [ %sum, %except.body ]
  ret i32 %res
}

define internal i32 @"?filt$0@0@TestExcept@@"(ptr %eh_ptrs, ptr %fp) {
entry:
  %rfp = call ptr @llvm.eh.recoverfp(ptr nonnull @TestExcept, ptr %fp)
  %loc = call ptr @llvm.localrecover(ptr nonnull @TestExcept, ptr %rfp, i32 0)
  %rec = load ptr, ptr %eh_ptrs, align 4
  %code = load i32, ptr %rec, align 4
  %val = load i32, ptr %loc, align 4
  %r = call i32 @filter_fn(i32 %code, i32 %val)
  ret i32 %r
}

define dso_local i32 @TestExceptAll(ptr %p) personality ptr @__C_specific_handler {
entry:
  %call = invoke i32 @risky(ptr %p)
          to label %cont unwind label %catch.dispatch

catch.dispatch:
  %cs = catchswitch within none [label %except.ret] unwind to caller

except.ret:
  %cp = catchpad within %cs [ptr null]
  catchret from %cp to label %except.body

except.body:
  br label %cont

cont:
  %res = phi i32 [ %call, %entry ], [ -1, %except.body ]
  ret i32 %res
}

define dso_local i32 @TestFinally(ptr %p) personality ptr @__C_specific_handler {
entry:
  %local = alloca i32, align 4
  call void (...) @llvm.localescape(ptr nonnull %local)
  store i32 99, ptr %local, align 4
  %call = invoke i32 @risky(ptr %p)
          to label %invoke.cont unwind label %ehcleanup

invoke.cont:
  %fp = call ptr @llvm.localaddress()
  %loc = call ptr @llvm.localrecover(ptr nonnull @TestFinally, ptr %fp, i32 0)
  call void @cleanup_fn(i32 0, ptr %loc)
  ret i32 %call

ehcleanup:
  %cp = cleanuppad within none []
  %fp2 = call ptr @llvm.localaddress()
  %loc2 = call ptr @llvm.localrecover(ptr nonnull @TestFinally, ptr %fp2, i32 0)
  call void @cleanup_fn(i32 1, ptr %loc2) [ "funclet"(token %cp) ]
  cleanupret from %cp unwind to caller
}

; ASM-LABEL: ..TestExcept:
; ASM: stwu 1, -[[FSE:[0-9]+]](1)
; ASM: stw 2, {{[0-9]+}}(1)
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: mr 31, 1
; ASM: [[PROLOG_E:\.Ltmp[0-9]+]]:
; ASM: .LTestExcept$frame_escape_0 =
; ASM: bl ..risky
; ASM: .LTestExcept$parent_frame_offset = -[[FSE]]
; ASM: [[FILT:\.Lseh_filt[0-9]+]]:
; ASM-NEXT: mr 4, 2
; ASM-NEXT: lwz 2, -4(2)
; ASM-NEXT: b "..?filt$0@0@TestExcept@@"
; ASM: .section .rdata,"dr"
; ASM: [[SCOPE_E:\.Lseh_scope[0-9]+]]:
; ASM-NEXT: .long 1
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long [[FILT]]
; ASM-NEXT: .long .LBB0_
; ASM: .section .pdata,"dr"
; ASM: .long ..TestExcept
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long __C_specific_handler
; ASM-NEXT: .long [[SCOPE_E]]
; ASM-NEXT: .long [[PROLOG_E]]

; ASM-LABEL: "..?filt$0@0@TestExcept@@":
; ASM: lis {{[0-9]+}}, .LTestExcept$parent_frame_offset@ha
; ASM: addi {{[0-9]+}}, {{[0-9]+}}, .LTestExcept$parent_frame_offset@l
; ASM: lis {{[0-9]+}}, .LTestExcept$frame_escape_0@ha
; ASM: addi {{[0-9]+}}, {{[0-9]+}}, .LTestExcept$frame_escape_0@l
; ASM: bl ..filter_fn

; ASM-LABEL: ..TestExceptAll:
; ASM: [[CATCHALL:\.Lseh_catchall[0-9]+]]:
; ASM-NEXT: li 3, 1
; ASM-NEXT: blr
; ASM: .section .rdata,"dr"
; ASM: .long 1
; ASM: .long [[CATCHALL]]
; ASM: .section .pdata,"dr"
; ASM: .long ..TestExceptAll
; ASM: .long __C_specific_handler

; ASM-LABEL: ..TestFinally:
; ASM: stwu 1, -[[FSF:[0-9]+]](1)
; ASM: stw 2, {{[0-9]+}}(1)
; ASM: bl ..risky
; ASM: # %ehcleanup
; ASM: mflr 0
; ASM: stwu 1, -[[FSF]](1)
; ASM: stw 0, {{[0-9]+}}(1)
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: addi 31, 2, -[[FSF]]
; ASM: lwz 2, -4(2)
; ASM: add 4, 31,
; ASM: bl ..cleanup_fn
; ASM: .section .pdata,"dr"
; ASM: .long ..TestFinally
; ASM: .long __C_specific_handler
; ASM: .long .LBB3_

; OBJ: Section {{.*}} .pdata {
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestExcept
; OBJ: IMAGE_REL_PPC_ADDR32 __C_specific_handler
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestExceptAll
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestFinally
