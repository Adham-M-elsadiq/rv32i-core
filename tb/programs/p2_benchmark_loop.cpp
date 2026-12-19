// Simple Nested-Loop Benchmark (4 x 5 = 20 iterations)
// Compile & run: g++ -O0 p2_benchmark_loop.cpp -o p2_benchmark_loop && ./p2_benchmark_loop
#include <iostream>

int main() {
    volatile int sum = 0;

    for (int outer = 0; outer < 4; outer++) {
        for (int inner = 0; inner < 5; inner++) {
            sum += 1;
        }
    }

    std::cout << "sum = " << sum << "\n";
    return sum; // Expected final value: 20 (0x14)
}
