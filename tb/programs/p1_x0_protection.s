# ============================================================
# p1_x0_protection.s — Phase 1 x0 Forwarding & Stall Guard Test
# ------------------------------------------------------------
# Targets:
#   1. ALU instructions writing x0 (reg_write=1, rd=0) must
#      NEVER forward non-zero results from EX/MEM or MEM/WB.
#   2. LUI targeting x0 must never forward into subsequent ops.
#   3. LW targeting x0 (mem_read=1, rd=0) must NEVER forward
#      loaded data and must NEVER trigger a load-use stall.
#   4. JAL targeting x0 (wb_sel=WB_PC4, rd=0) must never
#      forward PC+4 into x0 consumers at the jump target.
# ============================================================

    addi x1, x0, 42         # x1 = 42
    lui  x3, 1              # x3 = 0x1000
    sw   x1, 0(x3)          # dmem[0x1000] = 42

    # 1. Back-to-back ALU writes to x0 followed by x0 reads (EX/MEM & MEM/WB)
    addi x0, x1, 99         # attempts x0 = 141 (must stay 0!)
    add  x2, x0, x1         # must read x0 = 0 -> x2 = 42 (not 183)
    add  x4, x1, x0         # MEM/WB has rd=x0 -> must read x0 = 0 -> x4 = 42
    add  x0, x1, x2         # attempts x0 = 84
    sub  x5, x0, x0         # must read x0 = 0 on both rs1 & rs2 -> x5 = 0

    # 2. LUI targeting x0
    lui  x0, 123            # attempts x0 = 0x7B000
    or   x6, x0, x1         # must stay x6 = 42

    # 3. LW targeting x0 (mem_read=1, rd=0): must NOT stall and must NOT forward 42
    lw   x0, 0(x3)          # loads 42 targeting x0
    add  x7, x0, x1         # immediate consumer of x0 -> x7 = 42 (not 84)
    sw   x0, 4(x3)          # dmem[0x1004] must receive 0 (not 42)
    lw   x8, 4(x3)          # read back -> x8 = 0
    addi x9, x8, 7          # load-use on real reg x8 -> x9 = 7

    # 4. JAL targeting x0 (WB_PC4): must NOT forward PC+4 into x0
    jal  x0, after_jal
    addi x10, x0, 999       # skipped (flushed)
after_jal:
    add  x11, x0, x9        # immediate x0 read after jal x0 -> x11 = 7 (not PC+4+7)

    ebreak
