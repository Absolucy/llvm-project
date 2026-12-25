//===-- PPCTargetObjectFile.cpp - PPC Object Info -------------------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "PPCTargetObjectFile.h"
#include "MCTargetDesc/PPCMCAsmInfo.h"
#include "llvm/IR/Comdat.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/GlobalVariable.h"
#include "llvm/IR/Module.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCExpr.h"
#include "llvm/MC/MCSectionCOFF.h"

using namespace llvm;

void PPC64LinuxTargetObjectFile::initialize(MCContext &Ctx,
                                            const TargetMachine &TM,
                                            const Module &M) {
  TargetLoweringObjectFileELF::initialize(Ctx, TM, M);
}

MCSection *PPC64LinuxTargetObjectFile::SelectSectionForGlobal(
    const GlobalObject *GO, SectionKind Kind, const TargetMachine &TM) const {
  // Here override ReadOnlySection to DataRelROSection for PPC64 SVR4 ABI
  // when we have a constant that contains global relocations.  This is
  // necessary because of this ABI's handling of pointers to functions in
  // a shared library.  The address of a function is actually the address
  // of a function descriptor, which resides in the .opd section.  Generated
  // code uses the descriptor directly rather than going via the GOT as some
  // other ABIs do, which means that initialized function pointers must
  // reference the descriptor.  The linker must convert copy relocs of
  // pointers to functions in shared libraries into dynamic relocations,
  // because of an ordering problem with initialization of copy relocs and
  // PLT entries.  The dynamic relocation will be initialized by the dynamic
  // linker, so we must use DataRelROSection instead of ReadOnlySection.
  // For more information, see the description of ELIMINATE_COPY_RELOCS in
  // GNU ld.
  if (Kind.isReadOnly()) {
    const auto *GVar = dyn_cast<GlobalVariable>(GO);

    if (GVar && GVar->isConstant() &&
        GVar->getInitializer()->needsDynamicRelocation())
      Kind = SectionKind::getReadOnlyWithRel();
  }

  return TargetLoweringObjectFileELF::SelectSectionForGlobal(GO, Kind, TM);
}

const MCExpr *PPC64LinuxTargetObjectFile::
getDebugThreadLocalSymbol(const MCSymbol *Sym) const {
  const MCExpr *Expr =
      MCSymbolRefExpr::create(Sym, PPC::S_DTPREL, getContext());
  return MCBinaryExpr::createAdd(Expr,
                                 MCConstantExpr::create(0x8000, getContext()),
                                 getContext());
}

MCSection *PPCWinCOFFTargetObjectFile::remapFunctionComdatSection(
    MCSection *Sec, const GlobalObject *GO, const TargetMachine &TM) const {
  auto *COFFSec = static_cast<MCSectionCOFF *>(Sec);
  if (!COFFSec || !COFFSec->getCOMDATSymbol())
    return Sec;

  // On Windows NT PowerPC, a function's primary symbol (Foo) is its 8-byte
  // descriptor emitted in .rdata, while its code entry point (..Foo) is
  // emitted in .text (or an explicit code section such as .orpc). Use ..Foo as
  // the COMDAT leader for function sections (including private functions under
  // -ffunction-sections, aliases to functions, and explicit-section functions)
  // so associative .rdata/.pdata/.debug$S sections reference the code COMDAT
  // instead of self-referencing .rdata.
  const GlobalValue *ComdatGV = GO;
  if (const Comdat *C = GO->getComdat())
    if (const GlobalValue *Named = GO->getParent()->getNamedValue(C->getName()))
      ComdatGV = Named;

  if (isa_and_nonnull<Function>(ComdatGV->getAliaseeObject())) {
    MCSymbol *EntrySym = getFunctionEntryPointSymbol(ComdatGV, TM);
    return getContext().getCOFFSection(
        COFFSec->getName(), COFFSec->getCharacteristics(), EntrySym->getName(),
        COFFSec->getSelection(), COFFSec->getUniqueID());
  }
  return Sec;
}

MCSection *PPCWinCOFFTargetObjectFile::getExplicitSectionGlobal(
    const GlobalObject *GO, SectionKind Kind, const TargetMachine &TM) const {
  return remapFunctionComdatSection(
      TargetLoweringObjectFileCOFF::getExplicitSectionGlobal(GO, Kind, TM), GO,
      TM);
}

MCSection *PPCWinCOFFTargetObjectFile::SelectSectionForGlobal(
    const GlobalObject *GO, SectionKind Kind, const TargetMachine &TM) const {
  return remapFunctionComdatSection(
      TargetLoweringObjectFileCOFF::SelectSectionForGlobal(GO, Kind, TM), GO,
      TM);
}

MCSymbol *PPCWinCOFFTargetObjectFile::getFunctionEntryPointSymbol(
    const GlobalValue *GV, const TargetMachine &TM) const {
  SmallString<128> Name("..");
  getNameWithPrefix(Name, GV, TM);
  return getContext().getOrCreateSymbol(Name);
}

