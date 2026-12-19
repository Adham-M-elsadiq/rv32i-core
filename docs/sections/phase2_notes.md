# Phase 2: Exceptions & Branch Prediction

---

### 2.1 Design Summary
* **Branches (`rtl/id_stage.sv`, `rtl/ex_stage.sv`):**
  * `id_stage` decodes opcode `7'b1100011` into `is_branch`, `branch_funct3`, and B-type immediate (`imm_b`), flagging unsupported encodings as `illegal`.
  * `ex_stage` evaluates all 6 RV32I branch conditions (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) on forwarded operands and computes `pc + imm_b`.
* **Exceptions (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`):**
  * `id_stage` detects `ECALL` (`cause = 11`) and illegal instructions (`cause = 2`); `ex_stage` checks misaligned loads/stores (`cause = 4 / 6`) and misaligned jump/branch targets (`cause = 0`).
  * Synchronous faults commit in **MEM** (`trap_taken_mem`): older instructions in `MEM/WB` commit, `epc_q`/`cause_q` latch the fault, `mem_stage` and `MEM/WB` side effects are gated off, younger `IF/ID` and `ID/EX` slots are flushed, and Fetch redirects to `TRAP_VECTOR` (`0x0000_0100`).
* **Branch Predictor (`rtl/branch_predictor.sv`):**
  * 64-entry direct-mapped tagged BTB (`PC[7:2]` index, `PC[31:8]` tag) paired with 2-bit saturating BHT counters (`00` Strong NT, `01` Weak NT, `10` Weak T, `11` Strong T; reset to `2'b01`).
  * Combinationally redirects `IF` with 0-cycle penalty on BTB hit when `bht[1] == 1`; on EX resolution, updates counters/allocates entries and flushes `IF/ID` + `ID/EX` on misprediction (`redirect_ex`).

---

### 2.2 Verification Testbenches, Test Cases & CPI Comparison
| Test File (`.s`) | Target Scenario (Branch / Exception / Shadow) | Expected Behavior | Status (PASS/FAIL) |
| :--- | :--- | :--- | :---: |
| `tb/programs/p2_branch_demo.s` | Forward `if-else` (`bge` + `j`) and 3-iter loop (`bge` + `j`) | `a0 == 4`, `dmem[0x2000] == 4` | PASS |
| `tb/programs/p2_exception_demo.s` | `before = 42` before overflow `ecall`, `before = 99` flushed | `dmem[0x2000] == 42`, trap handler `0x100` writes `0xCA` | PASS |
| `tb/programs/p2_benchmark_loop.s` | 4x5 nested loop (`sum = 20`) with repeated backward `blt` branches | `a0 == 20`, `dmem[0x2000] == 20` | PASS |

**Static (Always Not-Taken) vs. Dynamic (2-Bit Predictor) Comparison:**

| Benchmark | Predictor Type | Total Cycles | Retired Instrs | Stall / Flush Cycles | CPI | Misprediction Rate (%) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `tb/programs/p2_branch_demo.s` | Static Not-Taken (Baseline) | 49 | 35 | 10 | 1.400 | 20.00% (`1/5`) |
| `tb/programs/p2_branch_demo.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 45 | 35 | 6 | 1.286 | 20.00% (`1/5`) |
| `tb/programs/p2_exception_demo.s` | Static Not-Taken (Baseline) | 28 | 20 | 4 | 1.400 | 0.00% (`0/1`) |
| `tb/programs/p2_exception_demo.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 28 | 20 | 4 | 1.400 | 0.00% (`0/1`) |
| `tb/programs/p2_benchmark_loop.s` | Static Not-Taken (Baseline) | 157 | 115 | 38 | 1.365 | 79.17% (`19/24`) |
| `tb/programs/p2_benchmark_loop.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 133 | 115 | 14 | 1.157 | 29.17% (`7/24`) |

* Waveform screenshot placeholder(s):
  * `![Phase 2 Branch Prediction & Exceptions Waveform](../figures/p2_branch_exception.png)`
  * *Caption:*

---

### 2.3 Explicit AI Usage (Phase 2)
* **Tool(s) Used:**
* **Prompts / Questions Asked:**
* **AI Output Summary:**
* **Verification & Corrections:**
