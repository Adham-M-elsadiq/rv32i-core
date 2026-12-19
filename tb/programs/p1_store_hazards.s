# ============================================================
# p1_store_hazards.s — Phase 1 Store Data/Address & Load-to-Store Stress
# ------------------------------------------------------------
# Targets:
#   1. ALU -> SW store-data forwarding via EX/MEM (fwd_b=2'b01)
#      and MEM/WB (fwd_b=2'b10) into ex_stage.store_data.
#   2. ALU -> SW base-address forwarding via EX/MEM (fwd_a=2'b01).
#   3. LW -> SW store-data hazard (1-cycle stall + fwd_b=2'b10).
#   4. LW -> SW base-address hazard (1-cycle stall + fwd_a=2'b10).
#   5. Back-to-back SW -> LW to the exact same memory address.
#   6. Sub-word stores (sb, sh) with forwarded data & addresses.
# ============================================================

    lui  x3, 1              # x3 = 0x1000

    # 1. ALU -> SW data forwarding (EX/MEM -> store_data) + immediate SW -> LW
    addi x1, x0, 0x123      # x1 = 0x123
    sw   x1, 0(x3)          # fwd_b = 2'b01 -> dmem[0x1000] = 0x123
    lw   x2, 0(x3)          # immediate reload -> x2 = 0x123

    # 2. ALU -> SW data forwarding (MEM/WB -> store_data)
    addi x4, x0, 0x456      # x4 = 0x456
    addi x5, x3, 4          # x5 = 0x1004 (ALU -> SW base address in EX/MEM!)
    sw   x4, 0(x5)          # fwd_a=2'b01 (x5=0x1004), fwd_b=2'b10 (x4=0x456)
    lw   x6, 4(x3)          # read back -> x6 = 0x456

    # 3. LW -> SW store-data hazard (load-use stall + MEM/WB forward into store_data)
    lw   x7, 0(x3)          # x7 = 0x123
    sw   x7, 8(x3)          # 1-cycle stall + fwd_b=2'b10 -> dmem[0x1008] = 0x123
    lw   x8, 8(x3)          # verify -> x8 = 0x123

    # 4. LW -> SW base-address hazard (load-use stall + MEM/WB forward into address)
    addi x9, x3, 12         # x9 = 0x100C
    sw   x9, 16(x3)         # dmem[0x1010] = 0x100C
    lw   x10, 16(x3)        # x10 = 0x100C
    sw   x6, 0(x10)         # 1-cycle stall + fwd_a=2'b10 -> dmem[0x100C] = 0x456
    lw   x11, 12(x3)        # verify -> x11 = 0x456

    # 5. Sub-word stores (sb, sh) with back-to-back forwarded data
    addi x12, x0, 0xAB      # x12 = 0xAB
    sb   x12, 20(x3)        # fwd_b=2'b01 -> byte[0x1014] = 0xAB
    lbu  x13, 20(x3)        # x13 = 0xAB
    addi x14, x13, 0x100    # load-use stall -> x14 = 0x1AB
    sh   x14, 24(x3)        # fwd_b=2'b01 -> half[0x1018] = 0x01AB
    lhu  x15, 24(x3)        # x15 = 0x01AB
    add  x16, x15, x11      # load-use stall -> x16 = 0x01AB + 0x456 = 0x601

    ebreak
