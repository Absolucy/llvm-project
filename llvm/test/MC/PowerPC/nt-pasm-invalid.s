# RUN: not llvm-mc -triple=powerpcle-pc-windows-msvc -filetype=obj %s -o %t 2>&1 | FileCheck %s
# RUN: not llvm-mc -triple=powerpcle-linux-gnu -filetype=obj %s -o %t 2>&1 | FileCheck %s --check-prefix=ELF

# CHECK: error: invalid operand for instruction
li r.32, 0
# CHECK: error: expected 'toc'
lwz r.3, [bad]item(r.toc)
# CHECK: error: invalid PASM section alignment
.new_section INIT,"rcx14"
# CHECK: error: invalid structure alignment
.struct 0
.align 32
# CHECK: error: structure offset overflow
.struct 0xffffffff
.space 1
# CHECK: error: expected newline
.reldata 1
# ELF: :[[@LINE+2]]:1: error: unknown directive
# ELF-NEXT: .rdata
.rdata
# CHECK: error: expected newline
.reldata 1
# ELF: error: invalid operand for instruction
# ELF-NEXT: li r.3, 1
li r.3, 1
