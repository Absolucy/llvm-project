# RUN: llvm-mc -triple=powerpcle-pc-windows-msvc -filetype=obj %s -o %t
# RUN: llvm-readobj --sections --relocations --hex-dump=INIT %t | FileCheck %s

# Offsets must be absolute and must not allocate storage in .text.
.struct 0
.space 5
slot: .space 4
# 42 "frame.s"
.align 3
length:

.new_section INIT,"rcx6"
.section INIT,"rcx6"
.asciiz "abc"
stwu r.sp, -length(sp)
stw r31, slot(r.1)
lwz r.4, [toc]item(r.toc)
lfd f.3, 8(rtoc)
cmpwi cr.7, r3, 0xffffd000
crand 0, cr.0 + 1, 3
rlwnm r.6, r.6, r.5, 1
# A symbol with a register spelling must still be a valid branch target.
bl sp
.pdata ; .long entry
.rdata ; .long .toc
.text
entry: blr

# CHECK: Name: .text
# CHECK: RawDataSize: 0x4
# CHECK: Name: INIT
# CHECK: IMAGE_SCN_ALIGN_64BYTES
# CHECK: IMAGE_SCN_MEM_EXECUTE
# CHECK: IMAGE_SCN_MEM_READ
# CHECK-NOT: IMAGE_SCN_MEM_WRITE
# CHECK: Name: .pdata
# CHECK: Name: .rdata
# CHECK: 0xC IMAGE_REL_PPC_TOCREL16 item
# CHECK: 0x20 IMAGE_REL_PPC_REL24 sp
# CHECK: 0x0 IMAGE_REL_PPC_ADDR32 entry
# CHECK: 0x0 IMAGE_REL_PPC_ADDR32 .toc
# CHECK: 0x00000000 61626300 f0ff2194 0500e193 00008280
# CHECK: 0x00000010 080062c8 00d0832f 021a014c fe2fc65c
