# ============================================================
# p1_jump_hazards.s — Phase 1 JAL/JALR Forwarding & Stall Stress
# ------------------------------------------------------------
# Targets:
#   1. JAL link register (WB_PC4) forwarded via EX/MEM
#      (exmem_fwd_data = exmem_pc4_q) to first instr at target.
#   2. ALU -> JALR target address forwarding (fwd_a=2'b01 into
#      ex_stage.jump_target = (rs1_fwd + imm) & ~1).
#   3. LW -> JALR load-use stall + MEM/WB forwarding into target.
#   4. JALR link register (WB_PC4) forwarded at target.
#   5. Squashed wrong-path instructions after JAL/JALR must NOT
#      corrupt registers or forward into target instructions.
# ============================================================

    lui  x3, 1              # PC=0x00: x3 = 0x1000

    # 1. JAL link register forwarding (PC+4 = 0x08) + flush of wrong-path ops
    jal  x1, target_a       # PC=0x04: x1 = 0x08, jump -> target_a (0x10)
    addi x1, x0, 999        # PC=0x08: MUST BE FLUSHED (must not overwrite x1!)
    addi x2, x0, 888        # PC=0x0C: MUST BE FLUSHED

target_a:
    addi x4, x1, 4          # PC=0x10: fwd x1 (0x08 via WB_PC4) -> x4 = 0x0C

    # 2. ALU -> JALR immediate target forwarding (EX/MEM -> jump_target)
    auipc x5, 0             # PC=0x14: x5 = 0x14
    addi  x5, x5, 20        # PC=0x18: fwd_a=2'b01 -> x5 = 0x28 (target_b)
    jalr  x6, x5, 0         # PC=0x1C: fwd_a=2'b01 -> jump to 0x28, x6 = 0x20
    addi  x6, x0, 777       # PC=0x20: MUST BE FLUSHED
    addi  x7, x0, 666       # PC=0x24: MUST BE FLUSHED

target_b:
    addi x8, x6, 1          # PC=0x28: consumes x6 = 0x20 -> x8 = 0x21

    # 3. LW -> JALR load-use stall + MEM/WB forwarding into jump_target
    auipc x9, 0             # PC=0x2C: x9 = 0x2C
    addi  x9, x9, 28        # PC=0x30: x9 = 0x48 (target_c)
    sw    x9, 0(x3)         # PC=0x34: dmem[0x1000] = 0x48
    lw    x10, 0(x3)        # PC=0x38: x10 = 0x48
    jalr  x11, x10, 0       # PC=0x3C: 1-cycle stall + fwd_a=2'b10 -> jump to 0x48, x11 = 0x40
    addi  x11, x0, 555      # PC=0x40: MUST BE FLUSHED
    addi  x12, x0, 444      # PC=0x44: MUST BE FLUSHED

target_c:
    add  x13, x11, x8       # PC=0x48: x13 = 0x40 + 0x21 = 0x61
    add  x14, x13, x4       # PC=0x4C: fwd_a=2'b01 -> x14 = 0x61 + 0x0C = 0x6D

    ebreak                  # PC=0x50
