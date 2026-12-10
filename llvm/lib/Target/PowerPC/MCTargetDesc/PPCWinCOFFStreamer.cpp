//===-- PPCWinCOFFStreamer.cpp - PowerPC Windows COFF Streamer ------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "MCTargetDesc/PPCMCTargetDesc.h"
#include "PPCTargetStreamer.h"
#include "llvm/MC/MCAsmBackend.h"
#include "llvm/MC/MCCodeEmitter.h"
#include "llvm/MC/MCObjectWriter.h"
#include "llvm/MC/MCWinCOFFStreamer.h"

using namespace llvm;

namespace {

class PPCWinCOFFStreamer : public MCWinCOFFStreamer {
public:
  PPCWinCOFFStreamer(MCContext &C, std::unique_ptr<MCAsmBackend> AB,
                     std::unique_ptr<MCCodeEmitter> CE,
                     std::unique_ptr<MCObjectWriter> OW)
      : MCWinCOFFStreamer(C, std::move(AB), std::move(CE), std::move(OW)) {}
};

class PPCTargetWinCOFFStreamer : public PPCTargetStreamer {
public:
  explicit PPCTargetWinCOFFStreamer(MCStreamer &S) : PPCTargetStreamer(S) {}
};

} // end anonymous namespace

MCStreamer *llvm::createPPCWinCOFFStreamer(MCContext &C,
                                           std::unique_ptr<MCAsmBackend> &&AB,
                                           std::unique_ptr<MCObjectWriter> &&OW,
                                           std::unique_ptr<MCCodeEmitter> &&CE) {
  return new PPCWinCOFFStreamer(C, std::move(AB), std::move(CE), std::move(OW));
}

MCTargetStreamer *llvm::createPPCTargetWinCOFFStreamer(MCStreamer &S) {
  return new PPCTargetWinCOFFStreamer(S);
}
