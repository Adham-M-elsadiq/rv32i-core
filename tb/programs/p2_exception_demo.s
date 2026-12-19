# ============================================================
# p2_exception_demo.s — Program 2: Precise Exception Boundary
# Run with:
#   ./scripts/p2_view_wave.sh tb/programs/p2_exception_demo.s --trap-vector 0x100
#
# Register Map:
#   x1 = before (10 -> 42; 99 flushed)  x2 = max_val (0x7FFFFFFF)
#   x3 = one (1)                        x4 = 0x00002000 (dmem base)
#   x5 = crash (max_val + one)          x6 = 0xCA (trap marker)
# ============================================================

    addi x1, x0, 10         # before = 10
    lui  x2, 0x80000000     # upper bits of INT_MAX
    addi x3, x0, 1          # one = 1
    lui  x4, 0x00002000     # dmem base = 0x00002000
    addi x2, x2, -1         # max_val = 0x7FFFFFFF (INT_MAX)
    nop
    sw   x1, 0(x4)          # dmem[0x2000] = 10 (3 instrs after lui x4)

    # 1. Older instruction: MUST complete and commit
    addi x1, x0, 42         # before = 42
    nop
    nop
    sw   x1, 0(x4)          # dmem[0x2000] = 42 (COMMITS before fault)

    # 2. Faulting instruction: Signed overflow triggers trap (-ftrapv)
    add  x5, x2, x3         # crash = 0x7FFFFFFF + 1 = 0x80000000 (signed wrap)
    nop
    nop
    bge  x5, x2, no_trap    # signed: 0x80000000 < 0x7FFFFFFF -> NOT taken!
    ecall                   # FAULT: trap commits in MEM -> jumps to 0x100

    # 3. Younger instructions: MUST be flushed and NEVER execute
    addi x1, x0, 99         # before = 99 (FLUSHED)
    sw   x1, 0(x4)          # dmem[0x2000] = 99 (FLUSHED; memory stays 42!)
    add  a0, x1, x5         # return before + crash (FLUSHED)

no_trap:
    ebreak

    # Pad 44 nops (20 + 44 = 64 words) so trap_handler starts at PC = 0x00000100
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop

# ============================================================
# TRAP HANDLER at PC = 0x00000100 (word index 64)
# ============================================================
trap_handler:
    addi x6, x0, 0xCA       # Record that precise exception handler ran
    nop
    nop
    sw   x6, 4(x4)          # dmem[0x2004] = 0xCA
    ebreak
