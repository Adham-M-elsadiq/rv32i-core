# ============================================================
# p2_no_hazard_demo.s — Hazard-Free Pipeline Demo (Phase 2 Branch)
# ------------------------------------------------------------
# Designed to run cleanly on the current RTL without forwarding,
# stalling, branch prediction, or exception handling:
#   - No branches or jumps (zero control hazards)
#   - At least 3 independent instructions / nops between every
#     register write and subsequent read (zero data hazards)
# Exercises: addi, lui, auipc, add, sub, xor, or, and, slli,
#            slt, sw, lw, and ebreak.
# ============================================================

    # Initialize independent registers
    addi  x1, x0, 15         # x1  = 15 (0x0000000F)
    addi  x2, x0, 9          # x2  = 9  (0x00000009)
    lui   x3, 0x00002000     # x3  = 0x00002000 (data memory base)
    auipc x4, 0x00000000     # x4  = PC (0x0000000C)
    addi  x16, x0, 0x55      # x16 = 0x55 (spacing for x2)

    # Register-register & immediate ALU operations (gap >= 3 instrs)
    add   x5, x1, x2         # x5  = 15 + 9 = 24 (0x18)
    sub   x6, x1, x2         # x6  = 15 - 9 = 6
    xor   x7, x1, x2         # x7  = 15 ^ 9 = 6
    or    x8, x1, x2         # x8  = 15 | 9 = 15 (0x0F)
    and   x9, x1, x2         # x9  = 15 & 9 = 9
    slli  x10, x1, 4         # x10 = 15 << 4 = 240 (0xF0)
    slt   x11, x2, x1        # x11 = (9 < 15) ? 1 : 0 = 1
    addi  x12, x4, 16        # x12 = 0x0C + 16 = 28 (0x1C)

    # Store results to data memory (x5, x6, x7 written >= 8 instrs ago)
    sw    x5, 0(x3)          # dmem[0x2000] = 24 (0x18)
    sw    x6, 4(x3)          # dmem[0x2004] = 6
    sw    x7, 12(x3)         # dmem[0x200C] = 6
    nop

    # Load stored values back from data memory
    lw    x13, 0(x3)         # x13 = dmem[0x2000] = 24 (0x18)
    lw    x14, 4(x3)         # x14 = dmem[0x2004] = 6
    nop
    nop
    nop

    # Combine loaded values (x13, x14 written >= 3 instrs ago)
    add   x15, x13, x14      # x15 = 24 + 6 = 30 (0x1E)
    nop
    nop
    nop

    # Store final result and halt cleanly
    sw    x15, 8(x3)         # dmem[0x2008] = 30 (0x1E)
    nop
    nop
    nop
    ebreak
