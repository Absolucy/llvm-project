# RUN: llvm-mc -triple=powerpcle-pc-windows-msvc -filetype=obj %s -o %t
# RUN: llvm-readobj --sections --relocations --hex-dump=.reldata %t | FileCheck %s
# RUN: not llvm-mc -triple=powerpcle-linux-gnu -filetype=obj %s -o %t 2>&1 | FileCheck %s --check-prefix=ELF

# PASM resumes the same section without padding on subsequent switches.
.text
.globl ..entry
..entry:
  blr
.rdata
.long 7
# ELF: :[[@LINE+2]]:1: error: unknown directive
# ELF-NEXT: .reldata
.reldata
.globl descriptor
descriptor:
.long ..entry, 42
.text
nop
.reldata
.long reference

# CHECK: Name: .rdata
# CHECK: RawDataSize: 0x4
# CHECK-NOT: IMAGE_SCN_MEM_WRITE
# CHECK: Name: .reldata
# CHECK: RawDataSize: 0xC
# CHECK: IMAGE_SCN_ALIGN_8BYTES
# CHECK: IMAGE_SCN_CNT_INITIALIZED_DATA
# CHECK-NOT: IMAGE_SCN_MEM_EXECUTE
# CHECK: IMAGE_SCN_MEM_READ
# CHECK: IMAGE_SCN_MEM_WRITE
# CHECK: Section ({{[0-9]+}}) .reldata {
# CHECK-NEXT: 0x0 IMAGE_REL_PPC_ADDR32 ..entry
# CHECK-NEXT: 0x8 IMAGE_REL_PPC_ADDR32 reference
# CHECK-NEXT: }
# CHECK: 0x00000000 00000000 2a000000 00000000
