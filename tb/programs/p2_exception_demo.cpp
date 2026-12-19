// Program 2: Precise Exception Handling (signed overflow with -ftrapv)
// Compile: g++ -O0 -ftrapv p2_exception_demo.cpp -o p2_exception_demo
#include <iostream>

int main() {
    volatile int before = 10;
    volatile int max_val = 2147483647; // INT_MAX (2^31 - 1)
    volatile int one = 1;

    // 1. Older instruction: MUST complete and commit
    before = 42;

    // 2. Faulting instruction: Signed overflow triggers trap (with -ftrapv)
    volatile int crash = max_val + one;

    // 3. Younger instruction: MUST be flushed and NEVER execute
    before = 99;

    return before + crash;
}
