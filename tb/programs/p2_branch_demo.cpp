// Program 1: Conditional + Unconditional Branching (no exceptions)
// Compile: g++ -O0 p2_branch_demo.cpp -o p2_branch_demo
#include <iostream>

int main() {
    volatile int a = 10;
    volatile int b = 20;
    volatile int result = 0;

    // 1. Forward Conditional + Unconditional Branch (if-else)
    if (a < b) {
        result += 1;
        // Compiler inserts an UNCONDITIONAL jump (j) here to skip the 'else' block
    } else {
        result += 99;
    }

    // 2. Loop with Conditional & Unconditional Branches
    for (volatile int i = 0; i < 3; i++) {
        result += i;
        // Compiler inserts an UNCONDITIONAL jump (j) at the end of the loop body
    }

    std::cout << "result = " << result << "\n";
    return result; // Final value in a0: 4 (1 + 0 + 1 + 2)
}
