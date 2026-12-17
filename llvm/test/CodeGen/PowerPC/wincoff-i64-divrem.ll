; RUN: llc -mtriple=powerpcle-pc-windows-msvc -mcpu=603 < %s | FileCheck %s --check-prefix=WIN
; RUN: llc -mtriple=powerpc-unknown-linux-gnu < %s | FileCheck %s --check-prefix=LINUX

define dso_local i64 @test_sdiv(i64 %a, i64 %b) {
; WIN-LABEL: ..test_sdiv:
; WIN: bl ..__i64div
; LINUX-LABEL: test_sdiv:
; LINUX: bl __divdi3
  %r = sdiv i64 %a, %b
  ret i64 %r
}

define dso_local i64 @test_udiv(i64 %a, i64 %b) {
; WIN-LABEL: ..test_udiv:
; WIN: bl ..__u64div
; LINUX-LABEL: test_udiv:
; LINUX: bl __udivdi3
  %r = udiv i64 %a, %b
  ret i64 %r
}

define dso_local i64 @test_srem(i64 %a, i64 %b) {
; WIN-LABEL: ..test_srem:
; WIN: bl ..__i64rem
; LINUX-LABEL: test_srem:
; LINUX: bl __moddi3
  %r = srem i64 %a, %b
  ret i64 %r
}

define dso_local i64 @test_urem(i64 %a, i64 %b) {
; WIN-LABEL: ..test_urem:
; WIN: bl ..__u64rem
; LINUX-LABEL: test_urem:
; LINUX: bl __umoddi3
  %r = urem i64 %a, %b
  ret i64 %r
}
