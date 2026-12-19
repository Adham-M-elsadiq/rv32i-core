# ============================================================
# p3_subword_dirty_wb.s — Phase 3 Final-Beat Store-Merge & Dirty Eviction Test
# ------------------------------------------------------------
# Stresses the subtlest corner of cache.sv S_REFILL:
#   - Store miss (`sb`/`sh`) targeting word 3 (offset +12..+15, beat_q == 3)
#     on a cold or evicted cache line so S_REFILL merges the sub-word write
#     with mem_resp_rdata on the final beat and marks the line dirty.
#   - Multi-way Set 1 conflicts (0x1010, 0x1110, 0x1210) forcing dirty
#     writeback of the sub-word-modified blocks, followed by reload and
#     signed/unsigned byte & halfword verification.
# ============================================================

    lui  x1, 1              # 0x1000
    addi x2, x0, 0x100      # set-conflict stride (same Set 1)
    addi x3, x0, 0xab       # byte pattern 0xab (MSB=1)
    addi x4, x0, 0xcd       # byte pattern 0xcd (MSB=1)
    addi x5, x0, 0x81       # build halfword 0x8123
    nop
    nop
    nop
    slli x5, x5, 8          # 0x8100
    addi x6, x1, 0x10       # x6 = 0x1010 (Set 1, tag A)
    nop
    nop
    nop
    ori  x5, x5, 0x23       # x5 = 0x8123
    add  x7, x6, x2         # x7 = 0x1110 (Set 1, tag B)
    nop
    nop
    nop
    add  x8, x7, x2         # x8 = 0x1210 (Set 1, tag C)
    nop
    nop
    nop

    # 1. Cold-miss sb directly into word 3, byte 3 (+15 -> beat_q == 3!) of Set 1 tag A
    sb   x3, 15(x6)         # 0x101f = 0xab (cold miss on beat 3, marks dirty)
    # 2. Cold-miss sh directly into word 3, half 1 (+14 -> beat_q == 3!) of Set 1 tag B
    sh   x5, 14(x7)         # 0x111e = 0x8123 (cold miss on beat 3, marks dirty)
    nop
    nop
    nop

    # 3. Also touch byte +12 of tag A (hit, preserves bytes +13..+15)
    sb   x4, 12(x6)         # 0x101c = 0xcd (word 3 now 0xab_00_00_cd)
    nop
    nop
    nop

    # 4. Cause Set 1 conflict to evict tag A (dirty writeback!) and tag B (dirty writeback!)
    sw   x3, 0(x8)          # 0x1210 (Set 1, tag C -> evicts tag A)
    addi x9, x8, 0x100      # x9 = 0x1310 (Set 1, tag D)
    nop
    nop
    nop
    sw   x4, 0(x9)          # 0x1310 (evicts tag B)
    nop
    nop
    nop

    # 5. Reload tag A and tag B from dmem; verify final-beat merge + dirty writeback!
    lw   x10, 12(x6)        # expected: 0xab0000cd
    lb   x11, 15(x6)        # expected: 0xffffffab
    lbu  x12, 15(x6)        # expected: 0x000000ab
    lh   x13, 14(x7)        # expected: 0xffff8123
    lhu  x14, 14(x7)        # expected: 0x00008123
    lw   x15, 12(x7)        # expected: 0x81230000
    nop
    nop
    nop

    add  x16, x10, x11
    add  x17, x12, x13
    add  x18, x14, x15
    nop
    nop
    nop
    add  x19, x16, x17
    nop
    nop
    nop
    add  x20, x19, x18
    nop
    nop
    nop
    sw   x20, 0(x6)
    nop
    nop
    nop
    ebreak
