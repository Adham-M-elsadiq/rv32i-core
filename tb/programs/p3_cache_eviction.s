# ============================================================
# p3_cache_eviction.s — Phase 3 2-Way Set-Associative Conflict & Writeback Test
# ------------------------------------------------------------
# D-cache geometry: 16 sets, 16-byte lines, 2-way LRU.
# Set index bits = addr[7:4]; stride 0x100 maps all addresses
# to Set 0 with distinct tags.
# Exercises:
#   - 2-way allocation (0x1000 -> way 0, 0x1100 -> way 1)
#   - LRU update on hit to 0x1000 (making 0x1100 LRU)
#   - Dirty eviction + writeback of 0x1100 when 0x1200 arrives
#   - Reload of evicted dirty line 0x1100 from dmem
# ============================================================

    lui  x1, 1              # x1 = 0x1000 (Set 0, tag A)
    addi x2, x0, 0x100      # stride = 256 bytes (same set, next tag)
    addi x3, x0, 111        # data A = 111
    addi x4, x0, 222        # data B = 222
    addi x5, x0, 333        # data C = 333
    add  x6, x1, x2         # x6 = 0x1100 (Set 0, tag B)
    nop
    nop
    nop
    add  x7, x6, x2         # x7 = 0x1200 (Set 0, tag C)
    nop
    nop
    nop

    # Fill both ways of Set 0 with dirty lines
    sw   x3, 0(x1)          # 0x1000 = 111 (miss -> way 0, dirty)
    sw   x4, 0(x6)          # 0x1100 = 222 (miss -> way 1, dirty)
    nop
    nop
    nop

    # Touch 0x1000 -> HIT (promotes way 0 to MRU, way 1 = 0x1100 becomes LRU)
    lw   x10, 0(x1)
    nop
    nop
    nop

    # Access 3rd conflicting address 0x1200 -> MISS, evicts & writes back 0x1100
    sw   x5, 0(x7)          # 0x1200 = 333
    nop
    nop
    nop

    # Re-read 0x1000 (should still be a HIT in way 0)
    lw   x11, 0(x1)
    # Re-read 0x1100 (MISS -> reloads written-back 222 from dmem, evicts 0x1200)
    lw   x12, 0(x6)
    # Re-read 0x1200 (MISS -> reloads written-back 333 from dmem)
    lw   x13, 0(x7)
    nop
    nop
    nop

    # Verify all loaded values sum to 111 + 222 + 333 = 666
    add  x14, x11, x12
    nop
    nop
    nop
    add  x15, x14, x13
    nop
    nop
    nop
    sw   x15, 4(x1)
    nop
    nop
    nop
    ebreak
