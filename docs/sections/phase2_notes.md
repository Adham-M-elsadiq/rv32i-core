# Phase 2: Exceptions & Branch Prediction

---

### 2.1 Design Summary
* **Branches (`rtl/id_stage.sv`, `rtl/ex_stage.sv`):**
  * `id_stage` decodes opcode `7'b1100011` into `ctrl.is_branch`, `ctrl.branch_funct3`, and B-type immediate (`imm_b`), flagging unsupported `funct3` encodings as `ctrl.illegal`.
  * `ex_stage` evaluates all 6 RV32I branch conditions (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) on forwarded operands (`rs1_fwd`, `rs2_fwd`) and computes `branch_target = pc + imm_b`.
* **Exceptions (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`):**
  * `id_stage` detects `ECALL` (`cause = 11`) and illegal instructions (`cause = 2`); `ex_stage` checks misaligned loads/stores (`cause = 4 / 6`) and misaligned jump/branch targets (`cause = 0`).
  * Synchronous faults commit precisely in **MEM** (`trap_taken_mem = exmem_valid_q && exmem_exc_valid_q`): older instructions in `MEM/WB` commit normally, `epc_q` and `cause_q` latch the faulting PC and cause, `mem_stage`, `MEM/WB`, and `exmem_reg_write` are gated off (`!trap_taken_mem`) so the faulting instruction has zero side effects and never forwards, younger `IF/ID` and `ID/EX` instructions are flushed, and Fetch redirects to `TRAP_VECTOR` (`0x0000_0100`).
* **Branch Predictor (`rtl/branch_predictor.sv`):**
  * 64-entry direct-mapped tagged BTB (`PC[7:2]` index, `PC[31:8]` tag) paired with 2-bit saturating BHT counters (`00` Strong NT, `01` Weak NT, `10` Weak T, `11` Strong T; reset to `2'b01`).
  * Combinationally redirects `IF` with 0-cycle penalty on BTB hit when `bht[1] == 1` (`!stall_if && pred_taken_if`); on EX resolution, updates counters/allocates entries (`bp_update_en` gated by `!ex_exc_valid && !trap_taken_mem`) and flushes `IF/ID` + `ID/EX` on misprediction (`redirect_ex`).
  * Enforces strict flush/stall priority: `trap_taken_mem > redirect_ex > load_use_stall`.

---

### 2.2 Verification Testbenches, Test Cases & CPI Comparison

All Phase 2 programs + Phase 0 regression compiled cleanly with **Verilator 5.032 (`-Wall`, 0 RTL warnings)** and passed **100%** against `sw/golden_model.py` *(exception tests run with `--trap-vector 0x100`; `sample_branch.s` requires Phase 1 forwarding and passes once merged with `phase1_hazards`)*:

| Test File (`.s`) | Target Scenario (Branch / Exception / Shadow) | Expected Behavior | Cycles / Ret (CPI) | EPC / Cause | Status |
| :--- | :--- | :--- | :---: | :---: | :---: |
| `tb/programs/phase0_basic.s` | Phase 0 baseline regression (no branches/traps) | Matches `golden_model.py` (21 retirements) | 35 / 31 (1.129) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_branch_demo.s` | Forward `if-else` (`bge` + `j`) and 3-iter loop (`bge` + `j`) | `a0 == 4`, `dmem[0x2000] == 4` | 45 / 35 (1.286) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_benchmark_loop.s` | 4×5 nested loop (`sum = 20`) with repeated backward `blt` branches | `a0 == 20`, `dmem[0x2000] == 20` | 133 / 115 (1.157) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_branch_all6_shadow.s` | All 6 branches (`BEQ/BNE/BLT/BGE/BLTU/BGEU`) + illegal/misaligned faults inside taken-branch shadows | `x10 == 0x3F`, `dmem[0x2000] == 0x3F`, 0 spurious traps | 48 / 32 (1.500) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_exception_demo.s` | Precise `ECALL` (`--trap-vector 0x100`): `before = 42` commits, `before = 99` flushed | `dmem[0x2000] == 42`, handler `0x100` writes `0xCA` to `0x2004` | 28 / 20 (1.400) | `0x003C` / `11` | **PASS** |
| `tb/programs/p2_exc_illegal.s` | Precise illegal instruction `.word 0xFFFFFFFF` (`--trap-vector 0x100`) | Older `0x11` commits, younger `0x99` flushed, handler writes `0x22` | 18 / 10 (1.800) | `0x0014` / `2` | **PASS** |
| `tb/programs/p2_exc_misaligned.s` | Precise misaligned store `sw x2, 2(x4)` (`--trap-vector 0x100`) | Faulting store suppressed, younger flushed, handler writes `0x66` | 18 / 10 (1.800) | `0x0014` / `6` | **PASS** |

**Static (Always Not-Taken) vs. Dynamic (2-Bit BHT + BTB) Comparison:**

| Benchmark | Predictor Type | Total Cycles | Retired Instrs | Stall / Flush Cycles | CPI | Misprediction Rate (%) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `tb/programs/p2_branch_demo.s` | Static Not-Taken (Baseline) | 49 | 35 | 10 | 1.400 | 20.00% (`1/5`) |
| `tb/programs/p2_branch_demo.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 45 | 35 | 6 | **1.286** | 20.00% (`1/5`) |
| `tb/programs/p2_exception_demo.s` | Static Not-Taken (Baseline) | 28 | 20 | 4 | 1.400 | 0.00% (`0/1`) |
| `tb/programs/p2_exception_demo.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 28 | 20 | 4 | **1.400** | 0.00% (`0/1`) |
| `tb/programs/p2_benchmark_loop.s` | Static Not-Taken (Baseline) | 157 | 115 | 38 | 1.365 | 79.17% (`19/24`) |
| `tb/programs/p2_benchmark_loop.s` | Dynamic 2-Bit BHT + BTB (Phase 2) | 133 | 115 | 14 | **1.157** | **29.17% (`7/24`)** |

* **Dynamic Prediction Speedup:** On the 4×5 nested loop (`p2_benchmark_loop.s`), the 2-bit BHT + tagged BTB cuts branch mispredictions from **79.17% (`19/24`) down to 29.17% (`7/24`)**, eliminating **24 flush cycles** (`38 → 14`) and improving CPI from **1.365 → 1.157** (**15.3% faster execution**).

#### Phase 2 Waveforms (`dump.vcd`)

![Phase 2 Dynamic 2-Bit BHT + BTB Branch Predictor Waveform](../figures/phase2/p2_branch_predictor.png)
*Caption: High-DPI waveform from `p2_benchmark_loop.s` (Cycles 10–36) showing cold BTB miss and 2-cycle flush on `blt` at `0x002C` (C13, `redirect_ex=1`, BHT `01 WNT → 10 WT`), followed by three 0-cycle BTB predicted-taken hits at C17/C21/C25 (`btb_hit=1`, `pred_taken_if=1`, `pred_target_if=0x0020`, `redirect_ex=0`, BHT saturating to `11 ST`), and clean loop-exit recovery at C31 (`11 ST → 10 WT`, `if_pc → 0x0030`).*

![Phase 2 Precise Synchronous Exception & Flush Waveform](../figures/phase2/p2_precise_exception.png)
*Caption: High-DPI waveform from `p2_exception_demo.s` (Cycles 11–28) showing `ecall` (`0x003C`) flagging `ex_exc_valid=1` in EX (C17) and committing `trap_taken_mem=1` in MEM (C18), latching `epc_q=0x003C` and `cause_q=11 (ECALL)` at C19 while flushing `IF/ID`, `ID/EX`, and `EX/MEM`, redirecting `if_pc` directly to `TRAP_VECTOR = 0x0100`, and retiring trap marker `x6 = 0x00CA` at C23.*

---

### 2.3 Explicit AI Usage (Phase 2)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:**
  1. Assisted with implementing RV32I branch decode/comparison (`rtl/id_stage.sv`, `rtl/ex_stage.sv`), the 64-entry tagged BTB + 2-bit saturating BHT (`rtl/branch_predictor.sv`), precise MEM-stage exception commit/flush logic (`rtl/core_top.sv`), and initial branch/exception/CPI benchmark tests (`p2_branch_demo.s`, `p2_benchmark_loop.s`, `p2_exception_demo.s`).
  2. Requested a full Phase 2 verification audit on `Phase2`, adding directed rubric coverage for all 6 branch types, wrong-path exceptions inside branch shadows (`p2_branch_all6_shadow.s`), illegal instruction (`p2_exc_illegal.s`), and misaligned store (`p2_exc_misaligned.s`), rendering high-DPI PNG waveforms, and completing `docs/sections/phase2_notes.md`.
* **AI Output Summary:**
  * Reviewed all Phase 2 RTL modules and confirmed 0 Verilator `-Wall` warnings and strict `trap_taken_mem > redirect_ex > stall` priority compliance.
  * Authored 3 additional directed stress tests (`p2_branch_all6_shadow.s`, `p2_exc_illegal.s`, `p2_exc_misaligned.s`), verified all 7 tests against `sw/golden_model.py`, generated `p2_branch_predictor.png` and `p2_precise_exception.png`, and updated `docs/sections/phase2_notes.md`.
* **Verification & Corrections:**
  * Verified all 6 Phase 2 tests + `phase0_basic.s` (`7/7 PASS`, 0 Verilator warnings) against `sw/golden_model.py` (passing `--trap-vector 0x100` for trap-handler tests) and checked `epc_q` (`0x003C`, `0x0014`, `0x0014`), `cause_q` (`11`, `2`, `6`), and performance counters (`perf_cycles_q`, `perf_retired_q`, `perf_branches_q`, `perf_branch_mispredicts_q`) directly in `dump.vcd`.
  * Visually verified both high-DPI PNG waveforms confirming 0-cycle BTB/BHT loop redirects, 2-bit counter saturation (`WNT → WT → ST → WT`), and exact MEM-stage trap flush with zero wrong-path retirement.
