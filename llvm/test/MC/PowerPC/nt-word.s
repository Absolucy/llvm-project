# RUN: llvm-mc -triple=powerpcle-pc-windows-msvc -filetype=obj %s -o %t
# RUN: llvm-readobj --relocations --hex-dump=.data %t | FileCheck %s
# RUN: llvm-mc -triple=powerpcle-linux-gnu -filetype=obj %s -o %t
# RUN: llvm-readobj --hex-dump=.data %t | FileCheck %s --check-prefix=ELF

# The PASM .word directive has the same width as .long. NT service
# tables use the low bit of a relocated address as a flag.
.data
.word 1, target+1, 0xabcd
.short 2

# CHECK: 0x4 IMAGE_REL_PPC_ADDR32 target
# CHECK: 0x00000000 01000000 01000000 cdab0000 0200
# ELF: 0x00000000 01000000 cdab0200
