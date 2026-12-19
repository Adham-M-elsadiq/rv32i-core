# ============================================================
# p3_tlb_walk.s — Phase 3 TLB Capacity Eviction & Single-Level PTW Test
# ------------------------------------------------------------
# dTLB geometry: 8 entries, 1 KB pages (PAGE_BITS=10, 0x400 bytes/page).
# Touches 10 distinct virtual pages (0x0000..0x2400) to overflow
# the 8-entry dTLB, trigger LRU eviction and hardware single-level
# page table walks, then verifies repeated page hits and JAL
# across I-cache lines.
# ============================================================

    addi x1, x0, 0x400      # 1 KB page stride
    addi x2, x0, 0          # page 0: 0x0000
    addi x10, x0, 10        # values 10..19
    addi x11, x0, 11
    addi x12, x0, 12
    addi x13, x0, 13
    addi x14, x0, 14
    addi x15, x0, 15
    addi x16, x0, 16
    addi x17, x0, 17
    addi x18, x0, 18
    addi x19, x0, 19

    # Compute base addresses for pages 1..9 (space >= 3 insns before use)
    add  x3, x2, x1         # page 1: 0x0400
    nop
    nop
    nop
    add  x4, x3, x1         # page 2: 0x0800
    nop
    nop
    nop
    add  x5, x4, x1         # page 3: 0x0c00
    nop
    nop
    nop
    add  x6, x5, x1         # page 4: 0x1000
    nop
    nop
    nop
    add  x7, x6, x1         # page 5: 0x1400
    nop
    nop
    nop
    add  x8, x7, x1         # page 6: 0x1800
    nop
    nop
    nop
    add  x9, x8, x1         # page 7: 0x1c00
    nop
    nop
    nop
    add  x20, x9, x1        # page 8: 0x2000
    nop
    nop
    nop
    add  x21, x20, x1       # page 9: 0x2400
    nop
    nop
    nop

    # Store across 10 pages -> 10 cold TLB misses + 2 capacity evictions
    sw   x10, 0(x2)         # VPN 0
    sw   x11, 0(x3)         # VPN 1
    sw   x12, 0(x4)         # VPN 2
    sw   x13, 0(x5)         # VPN 3
    sw   x14, 0(x6)         # VPN 4
    sw   x15, 0(x7)         # VPN 5
    sw   x16, 0(x8)         # VPN 6
    sw   x17, 0(x9)         # VPN 7
    sw   x18, 0(x20)        # VPN 8 (evicts VPN 0)
    sw   x19, 0(x21)        # VPN 9 (evicts VPN 1)

    # Same-page hits on VPN 9
    sw   x10, 4(x21)        # VPN 9 hit
    lw   x22, 0(x21)        # VPN 9 hit (19)
    lw   x23, 4(x21)        # VPN 9 hit (10)

    # Re-access evicted VPN 0 and VPN 1 -> TLB misses + PTW refills
    lw   x24, 0(x2)         # VPN 0 miss -> 10
    lw   x25, 0(x3)         # VPN 1 miss -> 11
    nop
    nop
    nop

    # Test JAL jump during execution
    jal  x26, verify_sum
    nop
    nop
    nop

verify_sum:
    add  x27, x22, x23      # 19 + 10 = 29
    add  x28, x24, x25      # 10 + 11 = 21
    nop
    nop
    nop
    add  x29, x27, x28      # 29 + 21 = 50
    nop
    nop
    nop
    sw   x29, 8(x21)
    nop
    nop
    nop
    ebreak
