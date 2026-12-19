# ============================================================
# p3_spatial_locality.s — Phase 3 Spatial/Temporal Locality & Sub-Word Test
# ------------------------------------------------------------
# Exercises sequential accesses within 16-byte cache lines
# (1 miss + 3 hits per line) and repeated temporal re-reads,
# plus byte/halfword/word stores and signed/unsigned loads.
# Hazard-free spacing (>= 3 instructions between dependencies).
# ============================================================

    addi x1, x0, 0x100      # base = 0x100
    addi x2, x0, 0x11       # val1
    addi x3, x0, 0x22       # val2
    addi x4, x0, 0x33       # val3
    addi x5, x0, 0x44       # val4

    # Block 0 (0x100..0x10f): 4 sequential word stores (1 miss, 3 hits)
    sw   x2, 0(x1)
    sw   x3, 4(x1)
    sw   x4, 8(x1)
    sw   x5, 12(x1)

    # Temporal reuse of Block 0: 4 sequential word loads (4 hits)
    lw   x6, 0(x1)
    lw   x7, 4(x1)
    lw   x8, 8(x1)
    lw   x9, 12(x1)

    # Block 1 (0x110..0x11f): sub-word stores (sb, sh) with sign/zero loads
    addi x10, x0, 0xfb      # 0x000000fb (MSB=1 -> -5 signed / 251 unsigned)
    addi x11, x0, 0x80      # 0x00000080
    nop
    nop
    nop
    slli x11, x11, 8        # 0x00008000
    nop
    nop
    nop
    ori  x11, x11, 0x88     # 0x00008088 (bit15=1 -> negative signed half / positive unsigned)
    nop
    nop
    nop
    sb   x10, 16(x1)        # 0x110 (miss, allocates block 1)
    sh   x11, 18(x1)        # 0x112 (hit)
    nop
    nop
    nop
    lb   x12, 16(x1)        # x12 = 0xfffffffb (hit)
    lbu  x13, 16(x1)        # x13 = 0x000000fb (hit)
    lh   x14, 18(x1)        # x14 = 0xffffff88 (hit)
    lhu  x15, 18(x1)        # x15 = 0x0000ff88 (hit)

    # Accumulate checksum to verify loaded data
    add  x16, x6, x7
    add  x17, x8, x9
    add  x18, x12, x13
    add  x19, x14, x15
    nop
    add  x20, x16, x17
    add  x21, x18, x19
    nop
    nop
    nop
    add  x22, x20, x21
    nop
    nop
    nop
    sw   x22, 20(x1)        # 0x114 (hit)
    nop
    nop
    nop
    ebreak
