# RV32I Pipelined Processor — Final Project Report

---

## Cover Page

* **Course:** [EECG341] Advanced Processor Architecture (Cairo University — Faculty of Engineering - EECE Department)
* **Instructor:** Dr. Hossam Fahmy
* **Teaching Assistant:** Eng. Hassan El-Menier
* **Project:** 5-Stage Pipelined RV32I Processor
* **Group Name:** `Group T1`
* **Demo Video Link:** https://drive.google.com/drive/folders/112KXtp4wBEkyBsrM3g19jWR2ypJS7nb-?usp=drive_link
* **Repository:** `https://github.com/Adham-M-elsadiq/rv32i-core` (Branch: `main` — Phases 0–3 + Bonus Integrated)

### Group Members & Contributions

| # | Full Name | Student ID | Sec | BN | GitHub | Primary Contribution(s) |
| :---: | :--- | :---: | :---: | :---: | :--- | :--- |
| 1 | Adham Mohamed Elsadiq | 91240142 | 1 | 17 | `Adham-M-elsadiq` | Phase 0 (Baseline Datapath Check) & Phase 2 (Exceptions & Branch Prediction) |
| 2 | Radwa Ahmed Abd-Elsattar | 91240969 | 2 | 6 | `Radwa-Ahmedx3` | Phase 1 (Pipeline Hazards) |
| 3 | Ahmed Wael Mohammed | 91240930 | 1 | 16 | `Euro-Max` | Phase 2 (Exceptions & Branch Prediction) |
| 4 | Kerolos Samir Khalil | 91240586 | 3 | 7 | `Kerolos-Samir-Karas` | Phase 3 (Memory Hierarchy) |
| 5 | Mark Youssef Shawky | 91240595 | 3 | 8 | `Mark-155` | Phase 3 (Memory Hierarchy) |
| 6 | Muhammad Sameer Abdelhamid Abdelhay | 91240662 | 3 | 21 | `mhmd-sameer309` | Phase 4 / Bonus (Assertions & Coverage) |

#### Phase Ownership Summary
* **Phase 0 (Baseline Datapath Check):** Adham Mohamed Elsadiq (`Adham-M-elsadiq`)
* **Phase 1 (Pipeline Hazards):** Radwa Ahmed Abd-Elsattar (`Radwa-Ahmedx3`)
* **Phase 2 (Exceptions & Branch Prediction):** Adham Mohamed Elsadiq (`Adham-M-elsadiq`) & Ahmed Wael Mohammed (`Euro-Max`)
* **Phase 3 (Memory Hierarchy):** Kerolos Samir Khalil (`Kerolos-Samir-Karas`) & Mark Youssef Shawky (`Mark-155`)
* **Phase 4 / Bonus (Assertions & Coverage):** Muhammad Sameer Abdelhamid Abdelhay (`mhmd-sameer309`)

---

## 0. Phase 0: Baseline Hazard-Free Datapath Verification

### 0.1 Test Program Design (`tb/programs/phase0_basic.s`)
The baseline core (`rtl/core_top.sv`) implements a 5-stage in-order scalar RV32I pipeline (`IF → ID → EX → MEM → WB`) separated by four clocked pipeline registers (`ifid_*_q`, `idex_*_q`, `exmem_*_q`, `memwb_*_q`). On active-low reset (`rst_n == 0`), `PC` resets to `0x0000_0000`, `ifid_instr_q` resets to `32'h0000_0013` (`NOP`), and all stage valid bits and `ctrl_t` structs clear to `'0` (inert bubbles). `regfile.sv` implements a 32×32 register file with `x0` hardwired to zero and combinational write-first WB-to-ID bypass.

`tb/programs/phase0_basic.s` is a **31-instruction** hazard-free RV32I smoke test exercising `addi`, `lui`, `add`, `sub`, `and`, `or`, `xor`, `sw`, `lw`, `nop`, and `ebreak`:
* **Init & Upper Immediate (`0x0000`–`0x0010`):** Initializes `x1 = 0x0F`, `x2 = 0x06`, `x4 = 0x55`, `x3 = 0x1000` (`dmem` base) plus a `nop` spacing gap.
* **ALU Ops (`0x0014`–`0x0024`):** Computes `x5 = 0x15`, `x6 = 0x09`, `x7 = 0x05`, `x8 = 0x0F`, `x9 = 0x5A`.
* **Stores & Loads (`0x0028`–`0x0048`):** Stores `x5, x6, x7, x9` to `dmem[0x1000..0x100C]` and loads them back into `x10..x13`.
* **Consumers & Halt (`0x004C`–`0x0078`):** Computes `x14 = x10 + x11 = 0x1E`, `x15 = x12 ^ x13 = 0x5F`, stores both to `0x1010`/`0x1014`, and halts cleanly with `ebreak`.
* **Hazard Avoidance:** Every producer-consumer register or memory pair is separated by at least **3 independent instructions or `nop`s**, guaranteeing zero forwarding needs, zero load-use stalls, zero branches, and zero exceptions on the unmodified starter RTL.

### 0.2 Verification Results & Waveforms
* **Result:** `make test PROGRAM=tb/programs/phase0_basic.s` compiled with **0 Verilator `-Wall` warnings** on unmodified starter RTL and printed **`PASS`** (`21` retirements: 15 non-`x0` register writes + 6 stores; `34` cycles to `ebreak` at `PC = 0x00000078`).
* **Instruction Pipeline Trace (`addi x1, x0, 15` = `0x00F00093`):** Cycle 1 `IF/ID` (`ifid_pc_q = 0x0000`, `ifid_instr_q = 0x00F00093`) → Cycle 2 `ID/EX` (`idex_rd_addr_q = 1`) → Cycle 3 `EX/MEM` (`exmem_alu_result_q = 0x000F`) → Cycle 4 `WB` (`wb_rd_we = 1`, `wb_rd_addr = 1`, `wb_rd_data = 0x000F`).

![Phase 0 Pipeline Waveform (Cycles 1–20)](figures/phase0/p0_pipeline_c1_20.png)

![Phase 0 Full Pipeline Waveform (Cycles 1–35)](figures/phase0/p0_pipeline_full.png)

### 0.3 Explicit AI Usage (Phase 0)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:** Requested inspection of `sw/asm.py` and `rtl/dmem.sv` bounds to author a hazard-free 31-instruction smoke test (`phase0_basic.s`), generate organized waveform views (`tb/view_pipeline.gtkw`, `tb/view_pipeline.vaporview.json`), extract a cycle-by-cycle VCD table, and render high-DPI PNG waveforms.
* **AI Output Summary:** Authored `tb/programs/phase0_basic.s`, generated waveform presets and Cycles 1–20 / 1–35 PNG diagrams, and documented the baseline architecture in `docs/sections/phase0_notes.md`.
* **Verification & Corrections:** Confirmed via `git status`/`git diff` that zero RTL files were modified, verified `make test PROGRAM=tb/programs/phase0_basic.s` passed against `sw/golden_model.py` (`21` retirements, `34` cycles, `0` warnings), and checked diagonal instruction progression in `dump.vcd`.

---

## 1. Phase 1: Pipeline Hazards, Forwarding & Load-Use Stalling

### 1.1 Design Summary
Implemented purely combinational hazard detection and operand forwarding in `rtl/hazard_unit.sv` (preserving all 15 ports wired in `rtl/core_top.sv`, 0 Verilator `-Wall` warnings):
* **Forwarding Priority (`EX/MEM > MEM/WB`):** Evaluates `fwd_a_sel` (`idex_rs1_addr`) and `fwd_b_sel` (`idex_rs2_addr`) independently, checking `exmem_reg_write && (exmem_rd_addr != 5'd0)` (`2'b01`) before `memwb_reg_write && (memwb_rd_addr != 5'd0)` (`2'b10`). Covers ALU chains, `ALU → SW` store data, `ALU → JALR`, and `JAL/JALR` `WB_PC4` forwarding with 0 stall cycles.
* **`x0` Protection:** Writes targeting `x0` (`rd == 5'd0`) are never forwarded and never trigger load-use stalls.
* **1-Cycle Load-Use Stalling:** Asserts `stall_if = stall_id = bubble_ex = 1` when `idex_mem_read && (idex_rd_addr != 5'd0)` matches `id_rs1_addr` or `id_rs2_addr`, holding `IF` and `IF/ID` while inserting a 1-cycle bubble into `ID/EX`; on the following cycle the load reaches `MEM/WB` and forwards via `2'b10`.

### 1.2 Verification Testbenches & Test Cases

| Test File (`.s`) | Target Hazard / Scenario | Cycles / Instrs (CPI) | EX/MEM Fwd | MEM/WB Fwd | Stalls | Status |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `tb/programs/phase0_basic.s` | Phase 0 hazard-free baseline regression | 35 / 31 (1.13) | 0 | 0 | 1* | **PASS** |
| `tb/programs/sample_hazards.s` | Baseline RAW + store fwd + load-use stall | 12 / 8 (1.50) | 3 | 3 | 1 | **PASS** |
| `tb/programs/p1_fwd_priority.s` | `EX/MEM > MEM/WB` priority conflicts + WB-to-ID bypass | 23 / 20 (1.15) | 11 | 3 | 0 | **PASS** |
| `tb/programs/p1_x0_protection.s` | ALU/`LUI`/`LW`/`JAL` targeting `x0` (0 stalls on `lw x0`) | 24 / 18 (1.33) | 1 | 4 | 1** | **PASS** |
| `tb/programs/p1_load_use_alu.s` | Load-use on `rs1`, `rs2`, both; sub-word loads; chained loads | 44 / 31 (1.42) | 0 | 15 | 10 | **PASS** |
| `tb/programs/p1_store_hazards.s` | `ALU/LW → SW` data & addr hazards, `SW → LW`, `sb`/`sh` | 32 / 24 (1.33) | 7 | 7 | 5 | **PASS** |
| `tb/programs/p1_jump_hazards.s` | `JAL`/`JALR` `WB_PC4` fwd, `ALU/LW → JALR`, flush isolation | 25 / 15 (1.67) | 5 | 1 | 1 | **PASS** |

*\*Benign conservative stall on `lw x13, 12(x3)` due to unconditional `rs2` slice matching `x12`. \*\*1 stall on real `lw x8 → addi x9, x8, 7`; 0 stalls on `lw x0`.*

![Phase 1 Forwarding & Load-Use Stall Waveform](figures/phase1/p1_sample_hazards.png)

![Phase 1 Forwarding Priority Waveform](figures/phase1/p1_fwd_priority.png)

### 1.3 Explicit AI Usage (Phase 1)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:** Requested read-only port/timing analysis of `hazard_unit.sv` and `core_top.sv`, implementation of forwarding/load-use stalling, 5 directed `p1_*.s` edge-case stress tests, regression execution, and PNG waveform extraction.
* **AI Output Summary:** Implemented `rtl/hazard_unit.sv` (with `lint_off UNUSEDSIGNAL` removed), authored 5 directed tests (`p1_fwd_priority.s`, `p1_x0_protection.s`, `p1_load_use_alu.s`, `p1_store_hazards.s`, `p1_jump_hazards.s`), and rendered `p1_sample_hazards.png` and `p1_fwd_priority.png`.
* **Verification & Corrections:** Rebuilt with Verilator 5.032 (`-Wall`, 0 warnings), verified **7 / 7 PASS** against `sw/golden_model.py`, inspected forwarding mux and stall counts in `dump.vcd`, and verified the 1-cycle conservative stall behavior in `phase0_basic.s`.

---

## 2. Phase 2: Exceptions & Branch Prediction

### 2.1 Design Summary
* **Branches (`rtl/id_stage.sv`, `rtl/ex_stage.sv`):** Decodes opcode `7'b1100011` and evaluates all 6 RV32I branch conditions (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`) in EX using forwarded operands (`rs1_fwd`, `rs2_fwd`).
* **Precise Exceptions (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`):** Detects illegal instructions (`cause = 2`), `ECALL` (`cause = 11`), misaligned loads/stores (`cause = 4 / 6`), and misaligned branch/jump targets (`cause = 0`). Commits precisely in MEM (`trap_taken_mem = exmem_valid_q && exmem_exc_valid_q`), latching `epc_q`/`cause_q`, gating off `mem_stage`, `MEM/WB`, `exmem_reg_write`, and `bp_update_en`, flushing younger `IF/ID` + `ID/EX` + `EX/MEM`, and redirecting `IF` to `TRAP_VECTOR = 0x0000_0100`.
* **Dynamic Branch Predictor (`rtl/branch_predictor.sv`):** 64-entry direct-mapped tagged BTB (`PC[7:2]` index, `PC[31:8]` tag) paired with 2-bit saturating BHT counters (`00` Strong NT, `01` Weak NT [reset], `10` Weak T, `11` Strong T). Provides 0-cycle IF redirect on BTB hit with `bht[1] == 1` and trains synchronously from EX (`!mem_stall && !ex_exc_valid && !trap_taken_mem`). Enforces `trap_taken_mem > redirect_ex > load_use_stall`.

### 2.2 Verification Testbenches, Test Cases & CPI Comparison

| Test File (`.s`) | Target Scenario (Branch / Exception / Shadow) | Expected Behavior | Cycles / Ret (CPI) | EPC / Cause | Status |
| :--- | :--- | :--- | :---: | :---: | :---: |
| `tb/programs/phase0_basic.s` | Phase 0 baseline regression | 21 retirements match golden | 35 / 31 (1.129) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_branch_demo.s` | Forward `if-else` + 3-iter loop (`bge`, `j`) | `a0 == 4`, `dmem[0x2000] == 4` | 45 / 35 (1.286) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_benchmark_loop.s` | 4×5 nested loop (`sum = 20`) with backward `blt` | `a0 == 20`, `dmem[0x2000] == 20` | 133 / 115 (1.157) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_branch_all6_shadow.s` | All 6 branches + illegal/misaligned ops in branch shadow | `x10 == 0x3F`, 0 spurious traps | 48 / 32 (1.500) | `0x0000` / `0` | **PASS** |
| `tb/programs/p2_exception_demo.s` | Precise `ECALL` (`--trap-vector 0x100`) | `dmem[0x2000]==42`, `0x2004==0xCA` | 28 / 20 (1.400) | `0x003C` / `11` | **PASS** |
| `tb/programs/p2_exc_illegal.s` | Precise illegal instruction `.word 0xFFFFFFFF` | Older `0x11` commits, handler `0x22` | 18 / 10 (1.800) | `0x0014` / `2` | **PASS** |
| `tb/programs/p2_exc_misaligned.s` | Precise misaligned store `sw x2, 2(x4)` | Store suppressed, handler `0x66` | 18 / 10 (1.800) | `0x0014` / `6` | **PASS** |

**Static (Always Not-Taken) vs. Dynamic (2-Bit BHT + BTB) Comparison:**

| Benchmark | Predictor Type | Total Cycles | Retired Instrs | Stall / Flush Cycles | CPI | Misprediction Rate (%) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `p2_branch_demo.s` | Static Not-Taken | 49 | 35 | 10 | 1.400 | 20.00% (`1/5`) |
| `p2_branch_demo.s` | Dynamic 2-Bit BHT + BTB | 45 | 35 | 6 | **1.286** | 20.00% (`1/5`) |
| `p2_exception_demo.s` | Static Not-Taken | 28 | 20 | 4 | 1.400 | 0.00% (`0/1`) |
| `p2_exception_demo.s` | Dynamic 2-Bit BHT + BTB | 28 | 20 | 4 | **1.400** | 0.00% (`0/1`) |
| `p2_benchmark_loop.s` | Static Not-Taken | 157 | 115 | 38 | 1.365 | 79.17% (`19/24`) |
| `p2_benchmark_loop.s` | Dynamic 2-Bit BHT + BTB | 133 | 115 | 14 | **1.157** | **29.17% (`7/24`)** |

*On the 4×5 nested loop, dynamic prediction lowers mispredictions from **79.17% → 29.17%**, eliminating 24 flush cycles and improving CPI by **15.3%** (`1.365 → 1.157`).*

![Phase 2 Dynamic 2-Bit BHT + BTB Branch Predictor Waveform](figures/phase2/p2_branch_predictor.png)

![Phase 2 Precise Synchronous Exception & Flush Waveform](figures/phase2/p2_precise_exception.png)

### 2.3 Explicit AI Usage (Phase 2)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:** Assisted with RV32I branch decode/comparison, 64-entry tagged BTB + 2-bit BHT implementation, precise MEM-stage exception commit/flush logic, and a verification audit adding all-6-branch/shadow/illegal/misaligned corner-case tests and PNG waveforms.
* **AI Output Summary:** Audited Phase 2 RTL (0 warnings), authored 3 additional directed stress tests (`p2_branch_all6_shadow.s`, `p2_exc_illegal.s`, `p2_exc_misaligned.s`), generated `p2_branch_predictor.png` and `p2_precise_exception.png`, and populated `docs/sections/phase2_notes.md`.
* **Verification & Corrections:** Verified **7 / 7 PASS** against `sw/golden_model.py` (`--trap-vector 0x100` for trap tests), confirmed `epc_q`, `cause_q`, and hardware performance counters (`perf_branches_q`, `perf_branch_mispredicts_q`) directly in `dump.vcd`, and visually verified BHT counter saturation and trap flushing in the waveforms.

---

## 3. Phase 3: Memory Hierarchy (Caches & TLB)

### 3.1 Design Summary
* **Cache (`rtl/cache.sv`):** Configurable set-associative cache instantiated as **16 sets × 2 ways × 16-byte lines (512 B)** for both I-cache (`if_stage.sv`) and D-cache (`mem_stage.sv`). Uses true 1-bit per-set **LRU** replacement, **write-back / write-allocate** with per-line valid/dirty bits, sub-word (`sb`/`sh`/`sw`) extraction and merge, 0-cycle hits, and multi-cycle `S_WRITEBACK → S_REFILL → S_RESPOND` against backing memory (`MEM_LATENCY = 2` cycles/beat).
* **TLB & Page Table Walker (`rtl/tlb.sv`):** 8-entry fully-associative **iTLB** and **dTLB** (`PAGE_BITS = 10`, 1 KB pages across 16 KB memory so >8-page traces trigger real capacity evictions) with valid/RWX permission bits, age-based true **LRU** (`age_q`), and a single-level hardware `page_table_walker` (`PT_ENTRIES = 64`, `PTW_LATENCY = 3` cycles: `PTW_IDLE → PTW_WALK → PTW_REFILL`).
* **Pipeline Integration (`rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv`):** `mem_stall = icache_stall || dcache_stall` holds highest priority (`mem_stall > trap_taken_mem > redirect_ex > load_use_stall`), freezing `IF`, `IF/ID`, `ID/EX`, and `EX/MEM`, capturing any retiring `MEM/WB` write into matching `ID/EX` operands, and bubbling `MEM/WB` to prevent double-retirement.

### 3.2 Verification Testbenches, Test Cases & Hit-Rate Measurements

| Test File / Trace | Access Pattern | I-Cache Hit | D-Cache Hit | iTLB Hit | dTLB Hit | Cycles / Ret (CPI) | Status |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `phase0_basic.s` | Baseline smoke test (10 D-mem ops) | 74.3% (26/35) | 80.0% (8/10) | 97.1% (34/35) | 90.0% (9/10) | 135 / 31 (4.35) | **PASS** |
| `sample_hazards.s` | Phase 1 RAW + load-use regression | 75.0% (9/12) | 50.0% (1/2) | 91.7% (11/12) | 50.0% (1/2) | 58 / 8 (7.25) | **PASS** |
| `p3_spatial_locality.s` | Spatial + temporal + sub-word loads/stores | 74.1% (43/58) | 86.7% (13/15) | 98.3% (57/58) | 93.3% (14/15) | 211 / 54 (3.91) | **PASS** |
| `p3_cache_eviction.s` | 2-way Set 0 conflict + dirty writeback | 73.5% (36/49) | 25.0% (2/8) | 98.0% (48/49) | 87.5% (7/8) | 235 / 45 (5.22) | **PASS** |
| `p3_tlb_walk.s` | 10-page stride overflowing 8-entry dTLB | 74.7% (65/87) | 18.8% (3/16) | 98.9% (86/87) | 25.0% (4/16) | 510 / 81 (6.30) | **PASS** |
| `p3_dcache_write_policy.s` | Clean eviction, clean→dirty, write-allocate | 74.4% (32/43) | 65.0% (13/20) | 97.7% (42/43) | 90.0% (18/20) | 230 / 39 (5.90) | **PASS** |
| `p3_subword_dirty_wb.s` | Sub-word (`sb`/`sh`) merges + dirty eviction | 75.0% (54/72) | 50.0% (6/12) | 98.6% (71/72) | 91.7% (11/12) | 329 / 68 (4.84) | **PASS** |
| `p3_tlb_lru_pingpong.s` | 8-entry dTLB LRU eviction & thrashing | 74.1% (63/85) | 0.0% (0/17) | 98.8% (84/85) | 29.4% (5/17) | 535 / 81 (6.60) | **PASS** |
| `p3_jal_dcache_stall.s` | `JAL`/`JALR` coinciding with D-cache stall | 73.9% (34/46) | 57.1% (4/7) | 97.8% (45/46) | 71.4% (5/7) | 195 / 38 (5.16) | **PASS** |
| `p3_stall_hazard_stress.s` | Simultaneous I/D stalls + forwarding + load-use | 73.7% (70/95) | 46.9% (15/32) | 96.8% (92/95) | 65.6% (21/32) | 625 / 85 (7.35) | **PASS** |
| `p3_itlb_icache_evict.s` | Multi-page instruction footprint (>8 iTLB) | 71.6% (63/88) | 66.7% (2/3) | 87.5% (77/88) | 66.7% (2/3) | 373 / 46 (8.11) | **PASS** |

*Compared to the ideal memory CPI (~1.13), realistic caches and TLBs yield CPI **3.91** on high-locality traces (`p3_spatial_locality.s`) and **6.30–8.11** under adversarial capacity/conflict thrashing.*

![Phase 3 D-Cache Dirty Eviction & Refill Waveform](figures/phase3/p3_dcache_miss_wb_hit.png)

![Phase 3 dTLB Miss, PTW Walk & Hit Waveform](figures/phase3/p3_tlb_miss_ptw_hit.png)

![Phase 3 D-Cache Writeback & Sub-word Merge Capture](figures/phase3/p3_dcache_wb.png)

![Phase 3 iTLB Eviction & PTW Refill Capture](figures/phase3/p3_itlb_ptw.png)

![Phase 3 JALR Held Across D-Cache Stall Capture](figures/phase3/p3_stall_jalr.png)

### 3.3 Explicit AI Usage (Phase 3)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:** Requested implementation of 2-way set-associative write-back caches (`rtl/cache.sv`), 8-entry LRU TLBs + single-level PTW (`rtl/tlb.sv`), pipeline `mem_stall` integration, 9 directed `p3_*.s` locality/eviction/cross-stall tests, and automated extraction of VCD hit rates and waveforms.
* **AI Output Summary:** Generated `cache.sv`, `tlb.sv`, stage wiring, 9 directed tests, hit-rate tables, and high-DPI PNG waveforms (`p3_dcache_miss_wb_hit.png`, `p3_tlb_miss_ptw_hit.png`).
* **Verification & Corrections:** Fixed Verilator `WIDTHEXPAND` lint warnings in `cache.sv` (0 RTL warnings), fixed `p3_spatial_locality.s` immediate encodings for `golden_model.py`, caught and fixed an infinite-loop branch offset bug in `p3_jal_dcache_stall.s` (`24 → 48`), and verified **11 / 11 PASS** against `sw/golden_model.py` and VCD counters.

---

## 4. Bonus: Assertions & Functional Coverage

### 4.1 Pipeline Invariants & Assertions (`rtl/core_top.sv`, `rtl/cache.sv`, `rtl/tlb.sv`)
Added **16 Verilator-compatible clocked immediate assertions (`assert`)** with per-assertion **Evaluation / Triggered / Failure** counters across `rtl/core_top.sv` (`A1–A3`, `B1–B3`, `C1–C6`), `rtl/cache.sv` (`D1–D3`), and `rtl/tlb.sv` (`D4`), exported at simulation end in `tb/tb_core.sv` (`cov_out/assertion_stats.csv`) and formatted by `sw/gen_report.py` into `docs/verification_report.md` (compiled with Verilator 5.032 `--assert -Wall`, **0 warnings**):

| ID | Module | Assertion Invariant | Evals | Trig | Fails | Status |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| `A1` | `core_top.sv` | Invalid instructions cannot assert `wb_rd_we` or `mem_read`/`mem_write` | 781 | 631 | 0 | **PASS** |
| `A2` | `core_top.sv` | Register `x0` always reads `32'd0` on both read ports | 781 | 606 | 0 | **PASS** |
| `A3` | `core_top.sv` | ALU operands `op_a`/`op_b` match `opa_sel`/`opb_sel` | 781 | 619 | 0 | **PASS** |
| `B1` | `core_top.sv` | `EX/MEM` forwarding priority over `MEM/WB` on `rs1`/`rs2` | 781 | 3 | 0 | **PASS** |
| `B2` | `core_top.sv` | No forwarding when source register is `x0` | 781 | 424 | 0 | **PASS** |
| `B3` | `core_top.sv` | Load-use dependency triggers `stall_if && stall_id && bubble_ex` | 781 | 15 | 0 | **PASS** |
| `C1` | `core_top.sv` | Flushed instruction after trap cannot write a register | 781 | 1 | 0 | **PASS** |
| `C2` | `core_top.sv` | Signed branch comparisons (`BLT`/`BGE`) match `$signed` reference | 781 | 26 | 0 | **PASS** |
| `C3` | `core_top.sv` | Unsigned branch comparisons (`BLTU`/`BGEU`) match unsigned reference | 781 | 11 | 0 | **PASS** |
| `C4` | `core_top.sv` | BHT 2-bit counter saturates at `2'b11`/`2'b00` without wrapping | 781 | 2 | 0 | **PASS** |
| `C5` | `core_top.sv` | Branch predictor update matches resolved branch/jump outcome | 781 | 16 | 0 | **PASS** |
| `C6` | `core_top.sv` | Younger `IF/ID`, `ID/EX`, `EX/MEM` slots flushed after exception | 781 | 1 | 0 | **PASS** |
| `D1` | `cache.sv` | Cache hit on word read returns exact data from matching way | 1562 | 160 | 0 | **PASS** |
| `D2` | `cache.sv` | Cache miss in `S_IDLE` transitions to `S_WRITEBACK` or `S_REFILL` | 1562 | 57 | 0 | **PASS** |
| `D3` | `cache.sv` | Cache replacement follows LRU when both ways are valid | 1562 | 4 | 0 | **PASS** |
| `D4` | `tlb.sv` | TLB hit returns correct physical address translation | 1562 | 222 | 0 | **PASS** |

### 4.2 Functional Coverage Results (`--coverage` & `verilator_coverage`)
Instrumented `rtl/core_top.sv` (7 `cover` points), `rtl/cache.sv` (3 `cover` points), and `rtl/tlb.sv` (2 `cover` points) with **12 SystemVerilog `cover` statements** (`B_C1–B_C3` hazards, `C_C1–C_C4` branches/exceptions, `D_C1–D_C5` cache/TLB), merged across representative Phase 1–3 tests via `make verify_all` (`verilator_coverage --write`) and reported by `sw/gen_report.py`:
* **Merged Result (`make verify_all`):** **16 / 16 assertions PASS (0 failures)** and **12 / 12 (100%) functional coverpoints HIT** (`B_C1`: 58, `B_C2`: 6, `B_C3`: 1, `C_C1`: 11, `C_C2`: 5, `C_C3`: 9, `C_C4`: 1, `D_C1`: 163, `D_C2`: 59, `D_C3`: 228 refill beats, `D_C4`: 222, `D_C5`: 55).
* **Full Regression:** All **23 / 23** Phase 0–3 `.s` programs pass with **0 Verilator warnings** and **0 assertion failures**.

### 4.3 Explicit AI Usage (Bonus)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:** Requested guidance and code review for adding Verilator-compatible assertions (`assert`) with evaluation/trigger tracking, SystemVerilog `cover` points with `verilator_coverage` merging (`Makefile` targets `verify_p0`–`verify_all`), automated reporting (`sw/gen_report.py`), and a full 23-test integration audit on `main`.
* **AI Output Summary:** Implemented 16 assertions (`A1–D4`) and 12 `cover` points (`B_C1–D_C5`) across `core_top.sv`, `cache.sv`, `tlb.sv`, and `tb_core.sv`, plus `sw/gen_report.py`, `docs/bonus_coverage_report.md`, and `docs/verification_report.md`.
* **Verification & Corrections:** Full 23-test regression on `p2_exc_illegal.s` caught a subtle edge case in `C6` where `prev_trap_taken_q <= trap_taken_mem` was not gated by `&& !mem_stall` during overlapping I-cache stalls; gating `prev_trap_taken_q <= trap_taken_mem && !mem_stall` and updating `make clean` resolved it cleanly with **23 / 23 PASS**, **16 / 16 assertions passing**, and **12 / 12 (100%) functional coverage**.
