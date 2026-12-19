# ============================================================
# p3_jal_dcache_stall.s — Phase 3 Control-Flow + mem_stall Priority Test
# ------------------------------------------------------------
# Stresses:
#   1. JAL in EX simultaneously with a D-cache/dTLB miss in MEM
#      (verifies mem_stall > pc_sel_jump priority so jump is held,
#       wrong-path IF/ID instructions are squashed only once, and
#       link register x1/x5 values are preserved).
#   2. JALR jump + simultaneous I-cache miss on target fetch.
#   3. No-op / wrong-path instructions right after JAL/JALR that
#      must NOT retire or mutate architectural state.
# ============================================================

    lui  x2, 1              # x2 = 0x1000
    addi x3, x0, 0x55
    addi x4, x0, 0x77
    addi x10, x0, 10        # enters WB while next sw misses in MEM

    # Cold dTLB + D-cache miss in MEM while JAL enters EX right behind it!
    sw   x3, 0(x2)          # MEM: dTLB + D-cache miss (mem_stall = 1)
    jal  x1, target_a       # EX during sw's mem_stall! Must stall then jump
    addi x20, x0, 99        # wrong-path: must be squashed
    sw   x4, 4(x2)          # wrong-path store: must NEVER execute!
    addi x21, x0, 88        # wrong-path: must be squashed

target_a:
    # Cold miss on new address (0x2000) followed immediately by JALR
    lui  x6, 2              # x6 = 0x2000
    auipc x7, 0             # x7 = current PC
    nop
    nop
    nop
    addi x7, x7, 48         # x7 -> target_b (12 instructions after auipc)
    nop
    nop
    nop
    sw   x4, 0(x6)          # MEM: VPN 2 dTLB + D-cache miss
    jalr x5, 0(x7)          # EX during sw's mem_stall -> jump to target_b
    addi x22, x0, 77        # wrong-path: must be squashed
    sw   x3, 8(x2)          # wrong-path store: must NEVER execute!

target_b:
    lw   x11, 0(x2)         # verify 0x1000 == 0x55 (and 0x1004 untouched)
    lw   x12, 0(x6)         # verify 0x2000 == 0x77
    lw   x13, 4(x2)         # verify wrong-path store did NOT happen (0)
    nop
    nop
    nop
    add  x14, x11, x12      # 0x55 + 0x77 = 0xcc
    add  x15, x1, x5        # link addresses check
    nop
    nop
    nop
    add  x16, x14, x13      # 0xcc + 0 = 0xcc
    nop
    nop
    nop
    sw   x16, 12(x2)
    sw   x15, 16(x2)
    nop
    nop
    nop
    ebreak
