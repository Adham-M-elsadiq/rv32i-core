# ============================================================
# p1_load_use_alu.s — Phase 1 Load-Use Stall & Sub-Word Load Stress
# ------------------------------------------------------------
# Targets:
#   1. Load-use stall on rs1 only, rs2 only, and both rs1 & rs2.
#   2. Sub-word load-use stalls (lb, lbu, lh, lhu) checking
#      sign/zero-extended MEM/WB forwarding after 1-cycle bubble.
#   3. Chained load-use pointer chase (lw -> lw -> addi).
#   4. Load-use stall coinciding with an independent WB commit
#      so the stalled ID instruction re-reads the updated regfile.
# ============================================================

    lui  x3, 1              # x3 = 0x1000
    addi x1, x0, 100        # x1 = 100
    addi x2, x0, -1         # x2 = 0xFFFFFFFF
    sw   x1, 0(x3)          # dmem[0x1000] = 100 (0x00000064)
    sw   x2, 4(x3)          # dmem[0x1004] = 0xFFFFFFFF

    # 1. Load-use on rs1 only
    lw   x4, 0(x3)          # x4 = 100
    addi x5, x4, 20         # 1-cycle stall + fwd_a=2'b10 -> x5 = 120

    # 2. Load-use on rs2 only
    lw   x6, 0(x3)          # x6 = 100
    sub  x7, x5, x6         # 1-cycle stall + fwd_b=2'b10 -> x7 = 20

    # 3. Load-use on BOTH rs1 and rs2
    lw   x8, 0(x3)          # x8 = 100
    add  x9, x8, x8         # 1-cycle stall + fwd_a=2'b10, fwd_b=2'b10 -> x9 = 200

    # 4. Sub-word load-use stalls (lb/lbu/lh/lhu on 0xFFFFFFFF)
    lb   x10, 4(x3)         # x10 = -1 (0xFFFFFFFF)
    addi x11, x10, 2        # stall + fwd_a -> x11 = 1
    lbu  x12, 4(x3)         # x12 = 255 (0x000000FF)
    addi x13, x12, 1        # stall + fwd_a -> x13 = 256
    lh   x14, 4(x3)         # x14 = -1 (0xFFFFFFFF)
    add  x15, x14, x13      # stall + fwd_a -> x15 = 255
    lhu  x16, 4(x3)         # x16 = 65535 (0x0000FFFF)
    sub  x17, x16, x15      # stall + fwd_a -> x17 = 65280

    # 5. Chained load-use pointer chase: dmem[0x1008] holds pointer 0x100C
    addi x18, x3, 12        # x18 = 0x100C
    addi x19, x0, 77        # x19 = 77
    sw   x18, 8(x3)         # dmem[0x1008] = 0x100C
    sw   x19, 12(x3)        # dmem[0x100C] = 77
    lw   x20, 8(x3)         # x20 = 0x100C
    lw   x21, 0(x20)        # stall + fwd_a (address) -> x21 = 77
    addi x22, x21, 23       # stall + fwd_a (value)   -> x22 = 100

    # 6. Load-use stall coinciding with WB write of the other source operand
    addi x23, x0, 55        # reaches WB when add x25 is stalled in ID
    nop
    lw   x24, 12(x3)        # x24 = 77 (in EX while x23 is in WB)
    add  x25, x24, x23      # stalls 1 cycle, re-reads x23=55, fwd x24=77 -> x25 = 132

    ebreak
