# ============================================================
# p2_exc_misaligned.s — Precise Misaligned Store Exception (cause = 6)
# Run with: python3 sw/run_test.py tb/programs/p2_exc_misaligned.s --trap-vector 0x100
# ============================================================

    lui  x4, 0x00002000     # PC=0x00: dmem base = 0x2000
    addi x1, x0, 0x44       # PC=0x04: valid store value
    addi x2, x0, 0x77       # PC=0x08: bad misaligned store value
    nop                     # PC=0x0C
    sw   x1, 0(x4)          # PC=0x10: older aligned store commits (dmem[0x2000] = 0x44)
    sw   x2, 2(x4)          # PC=0x14: MISALIGNED word store (0x2002) -> trap cause=6, epc=0x14
    addi x1, x0, 0x99       # PC=0x18: younger op -> MUST BE FLUSHED
    sw   x1, 0(x4)          # PC=0x1C: younger store -> MUST BE FLUSHED
    ebreak                  # PC=0x20

    # Pad 55 nops (9 + 55 = 64 words) so trap_handler sits at PC = 0x00000100
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop

trap_handler:               # PC = 0x00000100
    addi x6, x0, 0x66       # Handler marker for cause = 6 (misaligned store)
    nop
    nop
    sw   x6, 4(x4)          # dmem[0x2004] = 0x66
    ebreak
