# RUN: llvm-mc -triple=powerpcle-pc-windows-msvc -filetype=obj %s -o %t
# RUN: llvm-readobj --sections --relocations --hex-dump=.ydata %t | FileCheck %s
# RUN: not llvm-mc -triple=powerpcle-linux-gnu -filetype=obj %s -o %t 2>&1 | FileCheck %s --check-prefix=ELF

# PASM binds a label before naturally aligning the .long storage.
.struct 0
.space 3
first: .long 0
pair: .long 0, 0
length:

# ELF: :[[@LINE+2]]:1: error: unknown directive
# ELF-NEXT: .ydata
.ydata
.long first, pair, length
.rdata
.long 42
.ydata
.long handler

# CHECK: Name: .text
# CHECK: RawDataSize: 0x0
# CHECK: Name: .ydata
# CHECK: RawDataSize: 0x10
# CHECK: Characteristics [ (0x40400040)
# CHECK: IMAGE_SCN_ALIGN_8BYTES
# CHECK: IMAGE_SCN_CNT_INITIALIZED_DATA
# CHECK: IMAGE_SCN_MEM_READ
# CHECK-NOT: IMAGE_SCN_MEM_WRITE
# CHECK: Name: .rdata
# CHECK: Section ({{[0-9]+}}) .ydata {
# CHECK-NEXT: 0xC IMAGE_REL_PPC_ADDR32 handler
# CHECK-NEXT: }
# CHECK: 0x00000000 03000000 08000000 10000000 00000000
