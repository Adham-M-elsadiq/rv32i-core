# Phase 1: Pipeline Hazards, Forwarding & Load-Use Stalling

---

### 1.1 Design Summary

Implemented purely combinational hazard detection and data forwarding inside [rtl/hazard_unit.sv](../../rtl/hazard_unit.sv) (preserving all 15 existing ports already wired in `rtl/core_top.sv` and making zero changes to `core_top.sv` or other phases' RTL). Removed the starter `/* verilator lint_off UNUSEDSIGNAL */` pragma and assigned safe defaults (`2'b00` / `1'b0`) at the top of `always_comb` so Verilator `-Wall` confirms latch-free logic with 0 warnings.

* **Forwarding (`rtl/hazard_unit.sv` → `rtl/ex_stage.sv`):**
  * **`EX/MEM` vs. `MEM/WB` priority (`fwd_a_sel`, `fwd_b_sel`):** Computed independently for `idex_rs1_addr` (`fwd_a_sel`) and `idex_rs2_addr` (`fwd_b_sel`). `EX/MEM` (`2'b01`, feeding `exmem_fwd_data = (exmem_ctrl_q.wb_sel == WB_PC4) ? exmem_pc4_q : exmem_alu_result_q`) is checked **before** `MEM/WB` (`2'b10`, feeding `memwb_wb_data_q`), ensuring the youngest producer always wins on back-to-back writes to the same destination register. Because `ex_stage.sv` drives `store_data = rs2_fwd` and `jump_target = (rs1_fwd + imm) & ~1` directly from the forwarding mux outputs, `ALU → SW`, `ALU → JALR`, and `JAL/JALR` (`WB_PC4`) link-register hazards all forward with 0 stall cycles.
  * **`x0` protection (`rd == 5'd0` never forwarded):** Every forwarding check requires `exmem_reg_write && (exmem_rd_addr != 5'd0)` or `memwb_reg_write && (memwb_rd_addr != 5'd0)` (with valid-gating already applied in `core_top.sv`: `exmem_valid_q && exmem_ctrl_q.reg_write` and `memwb_valid_q && memwb_ctrl_q.reg_write`), preventing instructions targeting `x0` (`addi x0`, `lui x0`, `lw x0`, `jal x0`) from forwarding non-zero results.
  * **3-cycle RAW hazards:** Handled automatically by the combinational write-first WB-to-ID bypass inside `rtl/regfile.sv`.
* **Load-Use Stalling (`stall_if`, `stall_id`, `bubble_ex`):**
  * **1-cycle stall condition:** Asserts `load_use_hazard = idex_mem_read && (idex_rd_addr != 5'd0) && ((idex_rd_addr == id_rs1_addr) || (idex_rd_addr == id_rs2_addr))` and drives `stall_if = stall_id = bubble_ex = load_use_hazard`.
  * **Pipeline bubble & priority compliance:** On the stall cycle, `if_stage.sv` holds `pc_q`, `core_top.sv` holds `ifid_*_q`, and `bubble_ex` zeroes `idex_valid_q` and `idex_ctrl_q` (`'0`). On the very next cycle `idex_mem_read` drops to `0`, automatically releasing the stall after exactly 1 cycle; the consumer advances into `EX` while the load reaches `MEM/WB` and forwards loaded data via `2'b10`. Existing `jump_taken_ex` redirection in `if_stage.sv` and `core_top.sv` retains priority over `stall_if`/`stall_id`, preserving the team priority contract (`mem_stall` > `exception/branch_flush` > `load_use_stall`).
  * **Conservative `rs2` slice note:** Because `id_stage.sv` slices `rs2_addr = instr[24:20]` unconditionally for all formats, an immediate whose bits `[4:0]` match a preceding load's `rd` (e.g., `lw x12, 8(x3)` followed by `lw x13, 12(x3)` in `phase0_basic.s`) inserts 1 harmless extra bubble cycle without affecting architectural correctness.

---

### 1.2 Verification Testbenches & Test Cases

All 7 Phase 0 + Phase 1 tests were verified via `scripts/run_regression.sh` (`make test PROGRAM=...`) with **Verilator 5.032** (`-Wall`), achieving **`7 / 7 PASS`** and **0 Verilator warnings** against `sw/golden_model.py`:

| Test File (`.s`) | Target Hazard / Scenario | Cycles | Exec Instrs | CPI | EX/MEM Fwd | MEM/WB Fwd | Stalls | Status |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `tb/programs/phase0_basic.s` | Phase 0 hazard-free baseline regression (31 insns, 21 retirements) | 35 | 31 | 1.13 | 0 | 0 | 1* | **PASS** |
| `tb/programs/sample_hazards.s` | Baseline dual-stage RAW, `ALU → SW` store fwd, 1-cycle load-use stall (`add x5, x4, x4`), `EX/MEM` chain | 12 | 8 | 1.50 | 3 | 3 | 1 | **PASS** |
| `tb/programs/p1_fwd_priority.s` | `EX/MEM` > `MEM/WB` priority conflicts on `rs1`, `rs2`, and both; opposite-stage dual fwd; ALU chain + WB-to-ID bypass | 23 | 20 | 1.15 | 11 | 3 | 0 | **PASS** |
| `tb/programs/p1_x0_protection.s` | ALU, `LUI`, `LW`, and `JAL` targeting `x0` — verifies `x0` never forwards non-zero values and `lw x0` causes 0 stalls | 24 | 18 | 1.33 | 1 | 4 | 1** | **PASS** |
| `tb/programs/p1_load_use_alu.s` | Load-use on `rs1`, `rs2`, both; sub-word loads (`lb/lbu/lh/lhu`); chained pointer chase (`lw → lw → addi`); WB-coincident stall | 44 | 31 | 1.42 | 0 | 15 | 10 | **PASS** |
| `tb/programs/p1_store_hazards.s` | `ALU → SW` data/addr fwd, `LW → SW` data/addr load-use stalls, back-to-back `SW → LW`, `sb`/`sh` forwarding | 32 | 24 | 1.33 | 7 | 7 | 5 | **PASS** |
| `tb/programs/p1_jump_hazards.s` | `JAL`/`JALR` `WB_PC4` forwarding, `ALU → JALR` & `LW → JALR` target forwarding, wrong-path flush isolation | 25 | 15 | 1.67 | 5 | 1 | 1 | **PASS** |

*\*`phase0_basic.s`: 1 benign conservative stall from `lw x13, 12(x3)` immediate bits `[4:0] == 12` matching prior `lw x12`.*  
*\*\*`p1_x0_protection.s`: 1 stall only on real `lw x8` → `addi x9, x8, 7`; **0 stalls** on `lw x0`.*

#### Phase 1 Waveforms (`dump.vcd`)

![Phase 1 Forwarding & Load-Use Stall Waveform](../figures/phase1/p1_sample_hazards.png)
*Caption: Inspect `ifid_pc_q`, `idex_valid_q`, `fwd_a_sel`, `fwd_b_sel`, `stall_if`, `stall_id`, `bubble_ex`, and `wb_rd_data` in `dump.vcd` for `sample_hazards.s` — Cycle 4 shows simultaneous `fwd_a_sel=10 (WB)` and `fwd_b_sel=01 (EX)`, Cycle 5 shows `sw` store-data forwarding (`fwd_b_sel=01`), Cycle 6 asserts a 1-cycle load-use stall/bubble (`stall_if=stall_id=bubble_ex=1`) holding `0x0014` in `IF/ID` across Cycle 7 (`idex_valid_q=0`), and Cycle 8 forwards `0x000F` from `MEM/WB` on both operands (`10`) to produce `x5 = 0x001E`.*

![Phase 1 Forwarding Priority Waveform](../figures/phase1/p1_fwd_priority.png)
*Caption: Inspect `fwd_a_sel`, `fwd_b_sel`, `exmem_alu_result_q`, and `wb_rd_data` in `dump.vcd` for `p1_fwd_priority.s` — Cycles 4, 7, and 10 confirm `EX/MEM` (`01`) overrides `MEM/WB` (`10`) on double-writes to `x1`, `x3`, and `x5`, while Cycles 13 and 16 verify simultaneous opposite-stage forwarding with `stall_if = stall_id = bubble_ex = 0` throughout.*

---

### 1.3 Explicit AI Usage (Phase 1)

* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:**
  1. **Phase 1 Discovery (Read-Only):** Asked the agent to inspect `rtl/rv32i_pkg.sv`, `rtl/core_top.sv`, `rtl/hazard_unit.sv`, `rtl/ex_stage.sv`, `rtl/id_stage.sv`, `rtl/if_stage.sv`, and `rtl/regfile.sv` to map every `hazard_unit` port, explain cycle-by-cycle forwarding/stall timing and flush priority, and identify subtle edge cases (`x0`, stores, `JALR`, unconditional `rs1`/`rs2` bit slicing, reset).
  2. **Implementation, Directed Tests & Documentation:** Asked the agent to implement `rtl/hazard_unit.sv`, create 5 directed `tb/programs/p1_*.s` edge-case stress tests, run full regression via `scripts/run_regression.sh`, extract cycle/CPI/forwarding/stall metrics, render high-DPI PNG waveforms, and document Phase 1 in `docs/sections/phase1_notes.md`.
* **AI Output Summary:**
  * Produced a complete read-only port, timing, and edge-case specification for `hazard_unit.sv`.
  * Implemented combinational forwarding (`EX/MEM` > `MEM/WB`, `x0` protection) and 1-cycle load-use stalling in `rtl/hazard_unit.sv` with `lint_off UNUSEDSIGNAL` removed.
  * Authored 5 directed stress tests (`p1_fwd_priority.s`, `p1_x0_protection.s`, `p1_load_use_alu.s`, `p1_store_hazards.s`, `p1_jump_hazards.s`), executed regression (`7/7 PASS`, 0 warnings), and generated `p1_sample_hazards.png` and `p1_fwd_priority.png`.
* **Verification & Corrections:**
  * Rebuilt cleanly with `make clean && make build` on Verilator 5.032 (`-Wall`) and verified **0 warnings** and **zero modifications** outside `rtl/hazard_unit.sv` in `rtl/`.
  * Verified all 7 tests against `sw/golden_model.py` and parsed `dump.vcd` to confirm exact `EX/MEM` vs. `MEM/WB` forwarding counts, exact 1-cycle stall counts (including 0 stalls on `lw x0` in `p1_x0_protection.s`), and visually checked `p1_sample_hazards.png` and `p1_fwd_priority.png` cycle-by-cycle.
  * Confirmed the predicted 1-cycle conservative stall in `phase0_basic.s` (34 → 35 cycles due to `lw x13, 12(x3)` immediate bits `[4:0] == 12` matching `lw x12`) and verified exact `golden_model.py` retirement equivalence.
