# ============================================================
# p2_branch_demo.s — Program 1: Conditional & Unconditional Branches
# Run with:
#   ./scripts/p2_view_wave.sh tb/programs/p2_branch_demo.s
#
# Register Map:
#   x1 = a (10)            x2 = b (20)
#   a0 (x10) = result      x5 = i (0..3)
#   x6 = 3 (loop limit)    x7 = 0x00002000 (dmem base)
# Final value in a0 (x10) and dmem[0x2000] = 4 (1 + 0 + 1 + 2).
# ============================================================

    addi x1, x0, 10         # a = 10
    addi x2, x0, 20         # b = 20
    addi a0, x0, 0          # result = 0
    lui  x7, 0x00002000     # dmem base = 0x00002000
    addi x6, x0, 3          # loop limit = 3

    # 1. Forward Conditional + Unconditional Branch (if a < b)
    bge  x1, x2, else_blk   # if (a >= b) goto else_blk (NOT taken)
    addi a0, a0, 1          # result += 1 -> 1
    nop
    nop
    sw   a0, 0(x7)          # dmem[0x2000] = 1
    j    after_if           # Unconditional jump skips else_blk

else_blk:
    addi a0, a0, 99         # Should NEVER execute
    nop
    nop
    sw   a0, 0(x7)

after_if:
    # 2. Loop with Conditional & Unconditional Branches (i = 0; i < 3; i++)
    addi x5, x0, 0          # i = 0
    nop
    nop

loop_cond:
    bge  x5, x6, loop_done  # if (i >= 3) exit loop (NT, NT, NT, T)
    add  a0, a0, x5         # result += i
    addi x5, x5, 1          # i++
    nop
    nop
    j    loop_cond          # Unconditional jump back to loop header

loop_done:
    sw   a0, 0(x7)          # dmem[0x2000] = 4 (final a0 = 4)
    ebreak
