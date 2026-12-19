# ============================================================
# p2_benchmark_loop.s — Simple 4x5 Nested-Loop CPI Benchmark
# Run with:
#   ./scripts/p2_view_wave.sh tb/programs/p2_benchmark_loop.s
#
# Equivalent to C++:
#   for (outer = 0; outer < 4; outer++)
#     for (inner = 0; inner < 5; inner++)
#       sum += 1;
#
# Branch pattern:
#   - inner_loop `blt`: T, T, T, T, N  (repeated 4 times = 20 branches)
#   - outer_loop `blt`: T, T, T, N     (4 branches)
# Final value in a0 (x10) and dmem[0x2000] = 20 (0x14).
# ============================================================

    addi x1, x0, 0          # outer = 0
    addi x2, x0, 4          # outer_limit = 4
    addi x4, x0, 5          # inner_limit = 5
    addi a0, x0, 0          # sum = 0 (x10)
    lui  x7, 0x00002000     # dmem base = 0x00002000

outer_loop:
    addi x3, x0, 0          # inner = 0
    nop
    nop

inner_loop:
    addi x3, x3, 1          # inner++
    addi a0, a0, 1          # sum += 1
    nop
    blt  x3, x4, inner_loop # if (inner < 5) repeat (T, T, T, T, N)

    addi x1, x1, 1          # outer++
    nop
    nop
    blt  x1, x2, outer_loop # if (outer < 4) repeat (T, T, T, N)

    sw   a0, 0(x7)          # dmem[0x2000] = 20 (0x14)
    ebreak
