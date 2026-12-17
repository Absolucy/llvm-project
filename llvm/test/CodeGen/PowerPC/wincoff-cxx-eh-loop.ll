; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 -O3 < %s | FileCheck %s

; Regression test: a loop whose invoke unwinds to a cleanuppad that uses a
; loop-carried value (like Rust's Vec drop glue) must not trigger
; "WinEHPrepare failed to demote PHIs" when PPCLoopInstrFormPrep and
; HardwareLoops run with LCSSA enabled.

declare i32 @__CxxFrameHandler(...)
declare void @drop_elem(ptr)
declare void @free_buf(ptr) nounwind

define dso_local void @drop_vec_loop(ptr %base, i32 %len) personality ptr @__CxxFrameHandler {
entry:
  %empty = icmp eq i32 %len, 0
  br i1 %empty, label %done, label %loop

loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop.latch ]
  %elem = getelementptr inbounds ptr, ptr %base, i32 %i
  %p = load ptr, ptr %elem, align 4
  %next = add nuw nsw i32 %i, 1
  invoke void @drop_elem(ptr %p)
          to label %loop.latch unwind label %ehcleanup

loop.latch:
  %finished = icmp eq i32 %next, %len
  br i1 %finished, label %done, label %loop

ehcleanup:
  %cp = cleanuppad within none []
  %rest_done = icmp eq i32 %next, %len
  br i1 %rest_done, label %ehcleanup.end, label %ehcleanup.loop

ehcleanup.loop:
  %j = phi i32 [ %next, %ehcleanup ], [ %j.next, %ehcleanup.loop ]
  %rem_elem = getelementptr inbounds ptr, ptr %base, i32 %j
  %rem_p = load ptr, ptr %rem_elem, align 4
  call void @free_buf(ptr %rem_p) [ "funclet"(token %cp) ]
  %j.next = add nuw nsw i32 %j, 1
  %j.done = icmp eq i32 %j.next, %len
  br i1 %j.done, label %ehcleanup.end, label %ehcleanup.loop

ehcleanup.end:
  cleanupret from %cp unwind to caller

done:
  ret void
}

; CHECK-LABEL: ..drop_vec_loop:
; CHECK: bl ..drop_elem
; CHECK: # %ehcleanup
; CHECK: bl ..free_buf
; CHECK: .long 429065504
