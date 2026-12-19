# ============================================================
# p2_branch_all6_shadow.s — All 6 RV32I Branches + Exception in Branch Shadow
# ------------------------------------------------------------
# Exercises:
#   - BEQ, BNE, BLT, BGE, BLTU, BGEU (both signed & unsigned)
#   - Exception inside branch shadow: places an illegal opcode
#     (.word 0xFFFFFFFF) and a misaligned store immediately after
#     taken branches to verify wrong-path faults are flushed and
#     NEVER trap or mutate registers/memory.
#   - Hazard-free spacing (>= 3 ops/nops) so it runs standalone
#     on Phase 2 before Phase 1 forwarding is merged.
# ============================================================

    addi x1, x0, -5         # x1 = 0xFFFFFFFB (-5 signed, huge unsigned)
    addi x2, x0, 5          # x2 = 5
    addi x3, x0, 5          # x3 = 5
    lui  x7, 0x00002000     # dmem base = 0x2000
    addi x10, x0, 0         # bitmask of passed checks

    # 1. BEQ (taken): x2 == x3 -> jump over illegal instruction in branch shadow!
    beq  x2, x3, ok_beq
    .word 0xFFFFFFFF        # SHADOW FAULT: must be flushed (never trap!)
    addi x10, x0, 999       # SHADOW OP: must never retire
ok_beq:
    ori  x10, x10, 1        # bit 0 = BEQ pass

    # 2. BNE (taken): x1 != x2 -> jump over misaligned store in branch shadow!
    bne  x1, x2, ok_bne
    sw   x2, 1(x7)          # SHADOW FAULT (misaligned): must be flushed!
    addi x10, x0, 888       # SHADOW OP: must never retire
ok_bne:
    nop
    nop
    ori  x10, x10, 2        # bit 1 = BNE pass

    # 3. BLT (signed, taken): -5 < 5
    blt  x1, x2, ok_blt
    .word 0xFFFFFFFF        # SHADOW FAULT: must be flushed!
ok_blt:
    nop
    nop
    ori  x10, x10, 4        # bit 2 = BLT pass

    # 4. BGE (signed, taken): 5 >= -5
    bge  x2, x1, ok_bge
    .word 0xFFFFFFFF        # SHADOW FAULT: must be flushed!
ok_bge:
    nop
    nop
    ori  x10, x10, 8        # bit 3 = BGE pass

    # 5. BLTU (unsigned, taken): 5 < 0xFFFFFFFB
    bltu x2, x1, ok_bltu
    .word 0xFFFFFFFF        # SHADOW FAULT: must be flushed!
ok_bltu:
    nop
    nop
    ori  x10, x10, 16       # bit 4 = BLTU pass

    # 6. BGEU (unsigned, taken): 0xFFFFFFFB >= 5
    bgeu x1, x2, ok_bgeu
    .word 0xFFFFFFFF        # SHADOW FAULT: must be flushed!
ok_bgeu:
    nop
    nop
    ori  x10, x10, 32       # bit 5 = BGEU pass -> x10 = 63 (0x3F)
    nop
    nop
    nop
    sw   x10, 0(x7)         # dmem[0x2000] = 0x3F
    ebreak
