# ============================================================
# phase0_basic.s — Phase 0 Baseline Hazard-Free Smoke Test
# ------------------------------------------------------------
# Verifies the unmodified 5-stage RV32I pipeline (IF -> ID ->
# EX -> MEM -> WB) without forwarding or load-use stalling.
#
# Every producer-consumer pair (register and memory) is
# separated by at least 3 independent instructions or `nop`s.
# Data memory range is 0x0000..0x3FFF (16 KB in rtl/dmem.sv).
# ============================================================

    # 1. Initialize base operands and base address (0x00001000)
    addi x1, x0, 15         # x1 = 0x0000000f
    addi x2, x0, 6          # x2 = 0x00000006
    addi x4, x0, 0x55       # x4 = 0x00000055
    lui  x3, 1              # x3 = 0x00001000 (dmem base address)
    nop                     # 3-instruction gap after x2 write

    # 2. Arithmetic & logic operations (addi already exercised above)
    add  x5, x1, x2         # x5 = 15 + 6 = 21 (0x00000015)
    sub  x6, x1, x2         # x6 = 15 - 6 = 9  (0x00000009)
    and  x7, x1, x4         # x7 = 0x0f & 0x55 = 0x00000005
    or   x8, x1, x2         # x8 = 0x0f | 0x06 = 0x0000000f
    xor  x9, x1, x4         # x9 = 0x0f ^ 0x55 = 0x0000005a

    # 3. Store results to data memory (spaced >= 3 insns after writes)
    sw   x5, 0(x3)          # mem[0x1000] = 0x00000015
    sw   x6, 4(x3)          # mem[0x1004] = 0x00000009
    sw   x7, 8(x3)          # mem[0x1008] = 0x00000005
    sw   x9, 12(x3)         # mem[0x100c] = 0x0000005a

    # 4. Load values back from data memory (spaced >= 3 insns after sw)
    lw   x10, 0(x3)         # x10 = 0x00000015
    lw   x11, 4(x3)         # x11 = 0x00000009
    lw   x12, 8(x3)         # x12 = 0x00000005
    lw   x13, 12(x3)        # x13 = 0x0000005a
    nop                     # 3-instruction gap after x11 write

    # 5. Consume loaded values in ALU ops and store final results
    add  x14, x10, x11      # x14 = 21 + 9 = 30 (0x0000001e)
    nop                     # 3-instruction gap after x13 write
    xor  x15, x12, x13      # x15 = 0x05 ^ 0x5a = 0x0000005f
    nop
    nop
    nop
    sw   x14, 16(x3)        # mem[0x1010] = 0x0000001e
    sw   x15, 20(x3)        # mem[0x1014] = 0x0000005f
    nop
    nop
    nop

    ebreak                  # Clean simulation halt
