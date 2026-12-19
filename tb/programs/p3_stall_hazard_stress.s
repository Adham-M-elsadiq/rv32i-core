# ============================================================
# p3_stall_hazard_stress.s — Phase 3 Stall + Pipeline Hazard Overlap Stress
# ------------------------------------------------------------
# Exercises (no conditional branches):
#   1. Sequential cold I-cache line fetch (0x0030) overlapping with WB retire,
#      MEM D-cache hit (mem_done_q), and EX operand refresh from WB.
#   2. Dirty D-cache eviction (S_WRITEBACK + S_REFILL) in MEM simultaneously
#      with JALR (rd == rs1, EX/MEM forward) in EX + wrong-path store squash.
#   3. Load-use stall + D-cache miss (lw) -> 0-cycle JALR jumping onto a
#      cold iTLB page (0x0800: 3-cycle PTW + I-cache miss).
#   4. 10-page dTLB fill + capacity eviction (VPN 0..9) interleaved with
#      0-cycle back-to-back RAW and load-use hazards.
# ============================================================
    lui  x20, 1             # x20 = 0x1000 (Set 0, Tag A)
    addi x21, x20, 0x100    # x21 = 0x1100 (Set 0, Tag B)
    addi x22, x21, 0x100    # x22 = 0x1200 (Set 0, Tag C)
    addi x10, x0, 100
    addi x11, x0, 200
    sw   x10, 0(x20)        # warm 0x1000 in dTLB & D-cache
    sw   x11, 4(x20)        # 0x1004 = 200
    jal  x1, ic_cross_entry
ic_cross_entry:
    addi x1, x0, 11         # 0x0020 (in WB when 0x0030 misses I-cache)
    lw   x2, 0(x20)         # 0x0024 (hits D-cache in MEM during icache_stall -> mem_done_q)
    add  x3, x1, x10        # 0x0028 (in EX during icache_stall -> x1 refreshed from WB!)
    add  x4, x2, x3         # 0x002c (in ID during icache_stall)
    add  x5, x4, x1         # 0x0030 (cold I-cache line fetch! x5 = 222)

    # Dirty eviction in MEM while JALR (rd == rs1) is in EX
    sw   x5, 0(x20)         # 0x1000 dirty = 222
    sw   x3, 0(x21)         # 0x1100 dirty = 111
    lw   x6, 0(x20)         # hit 0x1000 -> 0x1100 becomes LRU
    addi x12, x0, 0x200
    add  x12, x12, x12      # x12 = 0x0400 (cold VPN 1, EX/MEM forward into jalr)
    lw   x7, 0(x22)         # MEM: S_WRITEBACK (0x1100) + S_REFILL (0x1200)
    jalr x12, 0(x12)        # EX during mem_stall! rd==rs1, jumps to VPN 1 (0x0400)
    addi x28, x0, 0x7ad     # wrong-path: must be squashed
    sw   x28, 0x40(x20)     # wrong-path store: must NEVER execute
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
vpn1_stage:
    addi x13, x12, 0        # consume JALR link PC+4 (survived mem_stall + PTW)
    addi x16, x0, 0x400
    add  x16, x16, x16      # x16 = 0x0800 (cold VPN 2!)
    sw   x16, 0x50(x20)     # Set 5 cold write-allocate: mem[0x1050] = 0x0800
    lw   x14, 0(x21)        # reload evicted dirty 0x1100 (111, D-cache miss!)
    add  x17, x14, x5       # 0-cycle load-use stall + D-cache miss -> x17 = 333
    # Load-use stall + hit/miss directly into JALR targeting cold VPN 2 (0x0800)
    lw   x18, 0x50(x20)
    jalr x15, 0(x18)        # 0-cycle load-use stall -> MEM/WB forward -> jump 0x0800
    addi x28, x0, 0x7ae     # wrong-path: must be squashed
    sw   x28, 0x60(x20)     # wrong-path store: must NEVER execute
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
vpn2_stage:
    add  x30, x17, x15      # combine x17 (333) + JALR link x15
    add  x30, x30, x13      # + JALR link x13
    addi x1, x0, 0x400      # 1 KB page stride
    addi x2, x0, 0x80       # VPN 0: 0x0080 (Set 8)
    add  x3, x2, x1         # VPN 1: 0x0480
    add  x4, x3, x1         # VPN 2: 0x0880
    add  x5, x4, x1         # VPN 3: 0x0c80
    add  x6, x5, x1         # VPN 4: 0x1080
    add  x7, x6, x1         # VPN 5: 0x1480
    add  x8, x7, x1         # VPN 6: 0x1880
    add  x9, x8, x1         # VPN 7: 0x1c80
    add  x10, x9, x1        # VPN 8: 0x2080
    add  x11, x10, x1       # VPN 9: 0x2480

    # 0-cycle store->load->add hazard chains across 10 pages (fills & evicts 8-entry dTLB!)
    addi x25, x0, 10
    sw   x25, 0(x2)         # VPN 0 PTW + D-cache miss
    lw   x26, 0(x2)         # hit
    add  x30, x30, x26      # load-use stall

    addi x25, x0, 11
    sw   x25, 0(x3)         # VPN 1 PTW + D-cache miss
    lw   x26, 0(x3)
    add  x30, x30, x26

    addi x25, x0, 12
    sw   x25, 0(x4)         # VPN 2 PTW + D-cache miss
    lw   x26, 0(x4)
    add  x30, x30, x26

    addi x25, x0, 13
    sw   x25, 0(x5)         # VPN 3 PTW + D-cache miss
    lw   x26, 0(x5)
    add  x30, x30, x26

    addi x25, x0, 14
    sw   x25, 0(x6)         # VPN 4 (already in dTLB from 0x1000! dTLB hit, D-cache miss)
    lw   x26, 0(x6)
    add  x30, x30, x26

    addi x25, x0, 15
    sw   x25, 0(x7)         # VPN 5 PTW
    lw   x26, 0(x7)
    add  x30, x30, x26

    addi x25, x0, 16
    sw   x25, 0(x8)         # VPN 6 PTW
    lw   x26, 0(x8)
    add  x30, x30, x26

    addi x25, x0, 17
    sw   x25, 0(x9)         # VPN 7 PTW (8 entries now full!)
    lw   x26, 0(x9)
    add  x30, x30, x26

    addi x25, x0, 18
    sw   x25, 0(x10)        # VPN 8 PTW -> evicts LRU dTLB entry!
    lw   x26, 0(x10)
    add  x30, x30, x26

    addi x25, x0, 19
    sw   x25, 0(x11)        # VPN 9 PTW -> evicts LRU dTLB entry!
    lw   x26, 0(x11)
    add  x30, x30, x26

    # Re-access evicted VPN 0 (dTLB miss + PTW refill) and verify data
    lw   x27, 0(x2)
    add  x30, x30, x27
    sw   x30, 8(x20)        # final checksum store
    ebreak
