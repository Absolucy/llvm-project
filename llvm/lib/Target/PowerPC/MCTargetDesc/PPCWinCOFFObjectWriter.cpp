//===-- PPCWinCOFFObjectWriter.cpp - PowerPC Windows COFF Writer ----------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "MCTargetDesc/PPCFixupKinds.h"
#include "MCTargetDesc/PPCMCAsmInfo.h"
#include "MCTargetDesc/PPCMCTargetDesc.h"
#include "llvm/BinaryFormat/COFF.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCExpr.h"
#include "llvm/MC/MCFixup.h"
#include "llvm/MC/MCValue.h"
#include "llvm/MC/MCWinCOFFObjectWriter.h"

using namespace llvm;

namespace {

class PPCWinCOFFObjectWriter : public MCWinCOFFObjectTargetWriter {
public:
  PPCWinCOFFObjectWriter()
      : MCWinCOFFObjectTargetWriter(COFF::IMAGE_FILE_MACHINE_POWERPC) {}

  unsigned getRelocType(MCContext &Ctx, const MCValue &Target,
                        const MCFixup &Fixup, bool IsCrossSection,
                        const MCAsmBackend &MAB) const override;
};

} // end anonymous namespace

unsigned PPCWinCOFFObjectWriter::getRelocType(MCContext &Ctx,
                                              const MCValue &Target,
                                              const MCFixup &Fixup,
                                              bool IsCrossSection,
                                              const MCAsmBackend &MAB) const {
  auto Spec = Target.getSpecifier();
  unsigned FixupKind = Fixup.getKind();

  if (IsCrossSection) {
    Ctx.reportError(Fixup.getLoc(),
                    "cannot represent cross-section subtraction in PPC COFF");
    return COFF::IMAGE_REL_PPC_ADDR32;
  }

  switch (FixupKind) {
  case FK_Data_4:
    switch (Spec) {
    case MCSymbolRefExpr::VK_COFF_IMGREL32:
      return COFF::IMAGE_REL_PPC_ADDR32NB;
    case PPC::S_COFF_SECREL:
      return COFF::IMAGE_REL_PPC_SECREL;
    default:
      return COFF::IMAGE_REL_PPC_ADDR32;
    }
  case FK_Data_8:
    return COFF::IMAGE_REL_PPC_ADDR64;
  case FK_SecRel_2:
    return COFF::IMAGE_REL_PPC_SECTION;
  case FK_SecRel_4:
    return COFF::IMAGE_REL_PPC_SECREL;
  case PPC::fixup_ppc_br24:
  case PPC::fixup_ppc_br24_notoc:
    return COFF::IMAGE_REL_PPC_REL24;
  case PPC::fixup_ppc_br24abs:
    return COFF::IMAGE_REL_PPC_ADDR24;
  case PPC::fixup_ppc_brcond14:
    return COFF::IMAGE_REL_PPC_REL14;
  case PPC::fixup_ppc_brcond14abs:
    return COFF::IMAGE_REL_PPC_ADDR14;
  case PPC::fixup_ppc_ifglue:
    return COFF::IMAGE_REL_PPC_IFGLUE;
  case PPC::fixup_ppc_half16:
    switch (Spec) {
    case PPC::S_TOC:
    case PPC::S_TOC_LO:
      return COFF::IMAGE_REL_PPC_TOCREL16;
    case PPC::S_HA:
    case PPC::S_HI:
      return COFF::IMAGE_REL_PPC_REFHI;
    case PPC::S_LO:
    case PPC::S_L:
      return COFF::IMAGE_REL_PPC_REFLO;
    case PPC::S_COFF_SECREL:
      return COFF::IMAGE_REL_PPC_SECREL16;
    default:
      return COFF::IMAGE_REL_PPC_ADDR16;
    }
  case PPC::fixup_ppc_half16ds:
  case PPC::fixup_ppc_half16dq:
    switch (Spec) {
    case PPC::S_TOC:
    case PPC::S_TOC_LO:
      return COFF::IMAGE_REL_PPC_TOCREL14;
    default:
      return COFF::IMAGE_REL_PPC_ADDR14;
    }
  default:
    Ctx.reportError(Fixup.getLoc(), "unsupported PowerPC COFF relocation type");
    return COFF::IMAGE_REL_PPC_ABSOLUTE;
  }
}

std::unique_ptr<MCObjectTargetWriter> llvm::createPPCWinCOFFObjectWriter() {
  return std::make_unique<PPCWinCOFFObjectWriter>();
}
