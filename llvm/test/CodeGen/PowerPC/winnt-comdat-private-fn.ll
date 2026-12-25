; RUN: llc -mtriple=powerpcle-pc-windows-msvc -function-sections -filetype=obj %s -o %t.obj
; RUN: llvm-readobj --symbols %t.obj | FileCheck %s

; Private functions under -function-sections and COMDAT functions with jump
; tables must use the .text entry point (..Sym) as COMDAT leader so associative
; .rdata descriptors and .pdata entries reference .text, never .rdata.

define private i32 @0(i32 %x) {
  %r = add i32 %x, 1
  ret i32 %r
}

$sw_comdat = comdat any

define weak_odr i32 @sw_comdat(i32 %x) comdat {
entry:
  switch i32 %x, label %def [
    i32 0, label %b0
    i32 1, label %b1
    i32 2, label %b2
    i32 3, label %b3
    i32 4, label %b4
  ]
b0:
  ret i32 10
b1:
  ret i32 20
b2:
  ret i32 30
b3:
  ret i32 40
b4:
  ret i32 50
def:
  %v = call i32 @0(i32 %x)
  ret i32 %v
}

$orpc_comdat = comdat any

define linkonce_odr i32 @orpc_comdat(i32 %x) section ".orpc" comdat {
entry:
  ret i32 %x
}

; CHECK-NOT: AssocSection: .rdata
; CHECK: AssocSection: .text
; CHECK: AssocSection: .orpc
