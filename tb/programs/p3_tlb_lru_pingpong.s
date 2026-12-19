# ============================================================
# p3_tlb_lru_pingpong.s — Phase 3 TLB True-LRU vs FIFO & Cross-Page Alias Test
# ------------------------------------------------------------
# Stresses:
#   1. Fills all 8 entries of dTLB (VPN 0..7, 1 KB pages 0x0000..0x1c00).
#   2. Re-accesses VPN 0 and VPN 1 to promote them to MRU (making VPN 2
#      and VPN 3 the true LRU victims rather than VPN 0/1 under FIFO).
#   3. Accesses VPN 8 (0x2000) and VPN 9 (0x2400), forcing eviction of
#      VPN 2 and VPN 3.
#   4. Re-accesses VPN 0, VPN 1 (must still be TLB hits) and VPN 2, VPN 3
#      (must miss & PTW refill), while all offsets (+0x10) share D-cache
#      Set 1 to stress simultaneous D-cache + dTLB evictions.
# ============================================================

    addi x1, x0, 0x400      # 1 KB page stride
    addi x2, x0, 0x10       # VPN 0 + offset 0x10 (Set 1)
    addi x10, x0, 100
    addi x11, x0, 101
    addi x12, x0, 102
    addi x13, x0, 103
    addi x14, x0, 104
    addi x15, x0, 105
    addi x16, x0, 106
    addi x17, x0, 107
    addi x18, x0, 108
    addi x19, x0, 109

    # Compute addresses for VPN 1..9 at offset +0x10
    add  x3, x2, x1         # VPN 1: 0x0410
    nop
    nop
    nop
    add  x4, x3, x1         # VPN 2: 0x0810
    nop
    nop
    nop
    add  x5, x4, x1         # VPN 3: 0x0c10
    nop
    nop
    nop
    add  x6, x5, x1         # VPN 4: 0x1010
    nop
    nop
    nop
    add  x7, x6, x1         # VPN 5: 0x1410
    nop
    nop
    nop
    add  x8, x7, x1         # VPN 6: 0x1810
    nop
    nop
    nop
    add  x9, x8, x1         # VPN 7: 0x1c10
    nop
    nop
    nop
    add  x20, x9, x1        # VPN 8: 0x2010
    nop
    nop
    nop
    add  x21, x20, x1       # VPN 9: 0x2410
    nop
    nop
    nop

    # Fill 8-entry dTLB: VPN 0..7
    sw   x10, 0(x2)
    sw   x11, 0(x3)
    sw   x12, 0(x4)
    sw   x13, 0(x5)
    sw   x14, 0(x6)
    sw   x15, 0(x7)
    sw   x16, 0(x8)
    sw   x17, 0(x9)

    # Touch VPN 0 and VPN 1 to promote them to MRU (LRU order -> VPN 2 oldest)
    lw   x22, 0(x2)
    lw   x23, 0(x3)

    # Overflow dTLB with VPN 8 and VPN 9 -> must evict VPN 2 and VPN 3
    sw   x18, 0(x20)
    sw   x19, 0(x21)

    # Verify VPN 0 and VPN 1 (still cached in TLB) and reload evicted VPN 2, VPN 3
    lw   x24, 0(x2)
    lw   x25, 0(x3)
    lw   x26, 0(x4)
    lw   x27, 0(x5)
    nop
    nop
    nop

    add  x28, x24, x25      # 100 + 101 = 201
    add  x29, x26, x27      # 102 + 103 = 205
    nop
    nop
    nop
    add  x30, x28, x29      # 406
    nop
    nop
    nop
    sw   x30, 4(x21)
    nop
    nop
    nop
    ebreak
