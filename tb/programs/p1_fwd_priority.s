# ============================================================
# p1_fwd_priority.s — Phase 1 Forwarding Priority & Dual-Operand Stress
# ------------------------------------------------------------
# Targets:
#   1. EX/MEM (2'b01) priority over MEM/WB (2'b10) when both
#      stages write the same destination register (rs1, rs2, both).
#   2. Simultaneous dual-operand forwarding from opposite stages:
#      (fwd_a=2'b10, fwd_b=2'b01) and (fwd_a=2'b01, fwd_b=2'b10).
#   3. Long back-to-back ALU dependency chain (0 stalls).
#   4. 3-cycle WB-to-ID regfile bypass interleaved with EX/MEM.
# ============================================================

    # 1. Double-write priority conflict on rs1 (EX/MEM must beat MEM/WB)
    addi x1, x0, 10         # older write: x1 = 10
    addi x1, x0, 25         # younger write: x1 = 25 (must win!)
    addi x2, x1, 5          # fwd_a = 2'b01 -> x2 = 30 (NOT 15)

    # 2. Double-write priority conflict on rs2 (EX/MEM must beat MEM/WB)
    addi x3, x0, 100        # older write: x3 = 100
    addi x3, x0, 7          # younger write: x3 = 7 (must win!)
    sub  x4, x2, x3         # fwd_b = 2'b01 (x3=7), x2 from WB/reg -> x4 = 23

    # 3. Double-write priority conflict on BOTH rs1 and rs2 simultaneously
    addi x5, x0, 3          # older write: x5 = 3
    addi x5, x0, 11         # younger write: x5 = 11 (must win on both!)
    add  x6, x5, x5         # fwd_a = 2'b01, fwd_b = 2'b01 -> x6 = 22

    # 4. Dual-stage forwarding: rs1 from MEM/WB (2'b10), rs2 from EX/MEM (2'b01)
    addi x7, x0, 40         # in MEM/WB when sub executes
    addi x8, x0, 13         # in EX/MEM when sub executes
    sub  x9, x7, x8         # fwd_a = 2'b10, fwd_b = 2'b01 -> x9 = 27

    # 5. Reversed dual-stage forwarding: rs1 from EX/MEM (2'b01), rs2 from MEM/WB (2'b10)
    addi x10, x0, 9         # in MEM/WB when sub executes
    addi x11, x0, 50        # in EX/MEM when sub executes
    sub  x12, x11, x10      # fwd_a = 2'b01, fwd_b = 2'b10 -> x12 = 41

    # 6. Back-to-back ALU chain + 3-cycle WB-to-ID bypass
    add  x13, x9, x12       # x13 = 27 + 41 = 68 (fwd_b=2'b01 on x12)
    xor  x14, x13, x6       # x14 = 68 ^ 22 = 82 (fwd_a=2'b01 on x13)
    slli x15, x14, 1        # x15 = 82 << 1 = 164 (fwd_a=2'b01 on x14)
    or   x16, x15, x13      # x16 = 164 | 68 = 228 (fwd_a=2'b01 on x15, WB-to-ID on x13)

    ebreak
