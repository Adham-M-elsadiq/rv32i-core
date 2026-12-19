# ============================================================
# p2_exc_illegal.s — Precise Illegal Instruction Exception (cause = 2)
# Run with: python3 sw/run_test.py tb/programs/p2_exc_illegal.s --trap-vector 0x100
# ============================================================

    lui  x4, 0x00002000     # PC=0x00: dmem base = 0x2000
    addi x1, x0, 0x11       # PC=0x04: older value
    nop                     # PC=0x08
    nop                     # PC=0x0C
    sw   x1, 0(x4)          # PC=0x10: older store commits (dmem[0x2000] = 0x11)
    .word 0xFFFFFFFF        # PC=0x14: ILLEGAL instruction -> trap cause=2, epc=0x14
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
    addi x6, x0, 0x22       # Handler marker for cause = 2 (illegal)
    nop
    nop
    sw   x6, 4(x4)          # dmem[0x2004] = 0x22
    ebreak
