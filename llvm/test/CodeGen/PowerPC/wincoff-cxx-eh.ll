; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 < %s | FileCheck %s --check-prefix=ASM
; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 -filetype=obj < %s | llvm-readobj -r - | FileCheck %s --check-prefix=OBJ

%rtti.TypeDescriptor2 = type { ptr, ptr, [3 x i8] }

$"??_R0H@8" = comdat any
@"??_7type_info@@6B@" = external constant ptr
@"??_R0H@8" = linkonce_odr global %rtti.TypeDescriptor2 { ptr @"??_7type_info@@6B@", ptr null, [3 x i8] c".H\00" }, comdat

declare i32 @__CxxFrameHandler(...)
declare void @may_throw()
declare void @dtor(ptr) nounwind

; Test 1: C++ try/catch with RAII cleanup funclet and catch object.
define dso_local i32 @TestCxxEH(i32 %a) personality ptr @__CxxFrameHandler {
entry:
  %obj = alloca i32, align 4
  %e = alloca i32, align 4
  store i32 %a, ptr %obj, align 4
  invoke void @may_throw()
          to label %try.cont unwind label %catch.dispatch

catch.dispatch:
  %cs = catchswitch within none [label %catch] unwind label %ehcleanup

catch:
  %cp = catchpad within %cs [ptr @"??_R0H@8", i32 0, ptr %e]
  %ev = load i32, ptr %e, align 4
  %ov = load i32, ptr %obj, align 4
  %sum = add i32 %ev, %ov
  store i32 %sum, ptr %obj, align 4
  catchret from %cp to label %try.cont

try.cont:
  %res = load i32, ptr %obj, align 4
  call void @dtor(ptr %obj)
  ret i32 %res

ehcleanup:
  %cl = cleanuppad within none []
  call void @dtor(ptr %obj) [ "funclet"(token %cl) ]
  cleanupret from %cl unwind to caller
}

; Test 2: Nested try/catch inside a catch block (verifies FuncletLayout places
; the inner catchret continuation inside the outer catch funclet with a
; 2-instruction TOC-reload landing trampoline).
define dso_local i32 @TestNestedInCatch() personality ptr @__CxxFrameHandler {
entry:
  %e1 = alloca i32, align 4
  %e2 = alloca i32, align 4
  %res = alloca i32, align 4
  store i32 0, ptr %res, align 4
  invoke void @may_throw()
          to label %done unwind label %outer.dispatch

outer.dispatch:
  %cs1 = catchswitch within none [label %outer.catch] unwind to caller

outer.catch:
  %cp1 = catchpad within %cs1 [ptr @"??_R0H@8", i32 0, ptr %e1]
  invoke void @may_throw() [ "funclet"(token %cp1) ]
          to label %inner.cont unwind label %inner.dispatch

inner.dispatch:
  %cs2 = catchswitch within %cp1 [label %inner.catch] unwind to caller

inner.catch:
  %cp2 = catchpad within %cs2 [ptr @"??_R0H@8", i32 0, ptr %e2]
  %v1 = load i32, ptr %e1, align 4
  %v2 = load i32, ptr %e2, align 4
  %s = add i32 %v1, %v2
  store i32 %s, ptr %res, align 4
  catchret from %cp2 to label %inner.cont

inner.cont:
  catchret from %cp1 to label %done

done:
  %out = load i32, ptr %res, align 4
  ret i32 %out
}

; ASM-LABEL: ..TestCxxEH:
; ASM: stw 2, 8(1)
; ASM: stwu 1, -[[FS0:[0-9]+]](1)
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: mr 31, 1
; ASM: [[PROLOG0:\.Ltmp[0-9]+]]:
; ASM: bl ..may_throw
; ASM: $catchret$TestCxxEH$0:
; ASM: # %ehcleanup
; ASM: mflr 0
; ASM: stwu 1, -[[FS0]](1)
; ASM: stw 0, {{[0-9]+}}(1)
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: addi 31, 2, -[[FS0]]
; ASM: lwz 2, 8(2)
; ASM: bl ..dtor
; ASM: # %catch
; ASM: stw 2, 8(1)
; ASM: mflr 0
; ASM: stwu 1, -[[FS0]](1)
; ASM: stw 0, {{[0-9]+}}(1)
; ASM: stw 31, {{[0-9]+}}(1)
; ASM: addi 31, 2, -[[FS0]]
; ASM: lwz 2, 8(2)
; ASM: lwz 3, $catchret$TestCxxEH$0@toc(2)
; ASM: blr
; ASM: .section .rdata,"dr"
; ASM: [[FI0:\.Lcxx_funcinfo[0-9]+]]:
; ASM-NEXT: .long 429065504
; ASM-NEXT: .long 3
; ASM-NEXT: .long .Lcxx_unwindmap
; ASM-NEXT: .long 1
; ASM-NEXT: .long .Lcxx_trymap
; ASM-NEXT: .long {{[0-9]+}}
; ASM-NEXT: .long .Lcxx_ip2state
; ASM-NEXT: .long 0
; ASM: .Lcxx_handlermap{{[0-9]+}}:
; ASM-NEXT: .long 0
; ASM-NEXT: .long "??_R0H@8"
; ASM-NEXT: .long -{{[0-9]+}}
; ASM-NEXT: .long .LBB0_
; ASM: .section .pdata,"dr"
; ASM: .long ..TestCxxEH
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long __CxxFrameHandler
; ASM-NEXT: .long [[FI0]]
; ASM-NEXT: .long [[PROLOG0]]
; Cleanup funclet .pdata has null handler/data:
; ASM: .long .LBB0_
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long 0
; ASM-NEXT: .long 0
; Catch funclet .pdata points to __CxxFrameHandler + parent FuncInfo:
; ASM: .long .LBB0_
; ASM-NEXT: .long .Ltmp
; ASM-NEXT: .long __CxxFrameHandler
; ASM-NEXT: .long [[FI0]]

; ASM-LABEL: ..TestNestedInCatch:
; ASM: # %inner.catch
; ASM: stw 2, 8(1)
; ASM: lwz 3, $catchret$TestNestedInCatch$[[INNER_IDX:[0-9]+]]@toc(2)
; ASM: blr
; ASM: # %outer.catch
; ASM: stw 2, 8(1)
; ASM: bl ..may_throw
; ASM: # %inner.cont
; ASM: lwz 3, $catchret$TestNestedInCatch$[[DONE_IDX:[0-9]+]]@toc(2)
; ASM: blr
; Catch-funclet continuation trampoline reloads TOC from parent EstablisherFrame+8:
; ASM: $catchret$TestNestedInCatch$[[INNER_IDX]]:
; ASM-NEXT: lwz 2, 8(2)
; ASM-NEXT: b .LBB1_

; OBJ: Section {{.*}} .text {
; OBJ: IMAGE_REL_PPC_TOCREL16 $catchret$TestCxxEH$0
; OBJ: IMAGE_REL_PPC_TOCREL16 $catchret$TestNestedInCatch$0
; OBJ: IMAGE_REL_PPC_TOCREL16 $catchret$TestNestedInCatch$1
; OBJ: Section {{.*}} .pdata {
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestCxxEH
; OBJ: IMAGE_REL_PPC_ADDR32 __CxxFrameHandler
; OBJ: IMAGE_REL_PPC_ADDR32 ..TestNestedInCatch
