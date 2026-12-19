# ============================================================
# p3_dcache_write_policy.s — Phase 3 D-Cache Write-Back & Allocate Test
# ------------------------------------------------------------
# D-cache: 16 sets x 16 B x 2-way, write-back + write-allocate, LRU.
# Exercises:
#   1. Clean eviction: load Set 2 Tag A (0x1020) & Tag B (0x1120),
#      hit Tag A (Tag B becomes LRU), load Tag C (0x1220) -> clean
#      eviction of Tag B (no writeback).
#   2. Clean-to-dirty upgrade on sub-word store HIT: sb/sh into clean
#      line 0x1020, then conflict-evict via Tag D (0x1320) & Tag E
#      (0x1420) to force S_WRITEBACK of 0x1020 to backing dmem.
#   3. Reload evicted line 0x1020 and verify lb/lbu/lh/lhu/lw + load-use.
#   4. Write-allocate on store miss (sw to word 3: 0x103c) followed
#      immediately by hit lw + load-use hazard, and spatial line hits.
# ============================================================

    lui  x1, 1              # x1 = 0x1000
    addi x2, x0, 0x100      # set-conflict stride (same set, next tag)

    # Compute Set 2 addresses (offset +0x20): 0x1020, 0x1120, 0x1220, 0x1320, 0x1420
    addi x10, x1, 0x20      # x10 = 0x1020 (Tag A)
    add  x11, x10, x2       # x11 = 0x1120 (Tag B)
    add  x12, x11, x2       # x12 = 0x1220 (Tag C)
    add  x13, x12, x2       # x13 = 0x1320 (Tag D)
    add  x14, x13, x2       # x14 = 0x1420 (Tag E)

    # 1. Clean loads + LRU hit + clean eviction of 0x1120
    lw   x3, 0(x10)         # miss -> Set 2 Way 0 (clean)
    lw   x4, 0(x11)         # miss -> Set 2 Way 1 (clean, Way 0 LRU)
    lw   x5, 0(x10)         # hit Way 0 -> Way 1 (0x1120) becomes LRU
    lw   x6, 0(x12)         # miss -> clean eviction of 0x1120 (no S_WRITEBACK)

    # 2. Sub-word store HITs on clean 0x1020 (must set dirty_mem = 1)
    addi x7, x0, 0x5a       # byte 0x5a
    addi x8, x0, 0x9b       # byte 0x9b (MSB=1 -> negative signed)
    addi x9, x0, 0x12       # build halfword 0x12f0
    slli x9, x9, 8
    ori  x9, x9, 0xf0       # x9 = 0x12f0
    sb   x7, 0(x10)         # hit Way 0 -> byte 0 = 0x5a, dirty=1
    sb   x8, 1(x10)         # hit Way 0 -> byte 1 = 0x9b, dirty=1
    sh   x9, 2(x10)         # hit Way 0 -> half 1 = 0x12f0, dirty=1

    # 3. Conflict-evict 0x1020 via 0x1320 and 0x1420 (triggers S_WRITEBACK!)
    lw   x15, 0(x13)        # miss -> evicts clean 0x1220, Way 0 (0x1020) is LRU
    lw   x16, 0(x14)        # miss -> DIRTY eviction + S_WRITEBACK of 0x1020!

    # 4. Reload 0x1020 from dmem and verify every sub-word + load-use hazard
    lw   x17, 0(x10)        # miss -> refills 0x12f09b5a from dmem
    add  x18, x17, x3       # 0-cycle load-use stall + forward -> 0x12f09b5a
    lb   x19, 1(x10)        # hit -> 0xffffff9b
    lbu  x20, 1(x10)        # hit -> 0x0000009b
    lh   x21, 2(x10)        # hit -> 0x000012f0
    lhu  x22, 0(x10)        # hit -> 0x00009b5a
    add  x23, x19, x20      # load-use stall on x20 -> 0xffffff9b + 0x9b = 0x36

    # 5. Write-allocate on store miss (Set 3, word 3: 0x103c) + immediate hit
    addi x24, x1, 0x30      # x24 = 0x1030 (Set 3)
    addi x25, x0, 0x333
    sw   x25, 12(x24)       # store miss at word 3 (0x103c) -> allocate + merge
    lw   x26, 12(x24)       # immediate hit on 0x103c
    addi x27, x26, 1        # load-use stall -> 0x334
    sw   x27, 0(x24)        # spatial hit on word 0 (0x1030)
    sw   x23, 8(x24)        # spatial hit on word 2 (0x1038)
    lw   x28, 0(x24)        # hit -> 0x334
    add  x29, x28, x18      # load-use stall -> 0x12f09b5a + 0x334
    sw   x29, 4(x24)        # final verification store

    ebreak
