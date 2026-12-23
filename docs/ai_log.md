# Explicit AI Usage Log — Group Risk V (`[EECG341]`)

**Course:** `[EECG341]` Advanced Processor Architecture (Cairo University — Faculty of Engineering — EECE)  
**Supervised by:** Dr. Hossam Fahmy · **Teaching Assistant:** Eng. Hassan El-Menier  
**Group Name:** **Risk V**

This log records our team's AI interactions per phase, mapped directly to the **Explicit AI Usage** sections in `docs/report_template.md`, `docs/sections/*.md`, and `docs/EECG341_RV32I_Final_Report.pdf`. All six team members standardized on a shared **5-Prompt Antigravity Playbook (Prompts 2–6)** anchored to `TEAM_RULES.md`:
* **Prompt 2:** Daily Teammate Kickoff (branch/file isolation & priority-contract guardrail)
* **Prompt 3:** Phase Discovery (read-only `plan` mode — ports, timing, and edge cases before coding)
* **Prompt 4:** RTL Code Review & Edge-Case Test Generator (bug/lint review without blind rewrites + `p[X]_*.s` stress tests)
* **Prompt 5:** Live Report & AI Usage Log Updater (`docs/sections/phase[X]_notes.md`)
* **Prompt 6:** Final Report Merger & Submission Check on `main`

---

## Phase 0: Baseline Hazard-Free Datapath Verification

### Entry 0.1
- **Date:** 2026-12-19
- **Team Member:** Adham Mohamed Elsadiq (`Adham-M-elsadiq`)
- **Tool:** Google Antigravity
- **Prompt:** Playbook Prompts 2, 3, and 5 — inspect `sw/asm.py`, `rtl/dmem.sv` bounds, and `tb/programs/phase0_basic.s`; author a 31-instruction hazard-free smoke test with ≥3-instruction spacing without editing `rtl/`; generate GTKWave/VaporView presets, Cycles 1–20 trace table, and PNG waveforms.
- **Output Summary:** Authored `tb/programs/phase0_basic.s`, `tb/view_pipeline.gtkw`, `tb/view_pipeline.vaporview.json`, `p0_pipeline_c1_20.png`, `p0_pipeline_full.png`, and `docs/sections/phase0_notes.md`.
- **Verification/Corrections Made:** Confirmed via `git status`/`git diff` that zero RTL files were modified; ran `make test PROGRAM=tb/programs/phase0_basic.s` (`PASS`, 21 retirements, 34 cycles, 0 Verilator warnings) and verified diagonal instruction progression in `dump.vcd`.

---

## Phase 1: Pipeline Hazards, Forwarding & Load-Use Stalling

### Entry 1.1
- **Date:** 2026-12-20
- **Team Member:** Radwa Ahmed Abd-Elsattar (`Radwa-Ahmedx3`)
- **Tool:** Google Antigravity
- **Prompt:** Playbook Prompts 2, 3, 4, and 5 — read-only port/timing/edge-case discovery of `hazard_unit.sv` & `core_top.sv`, RTL implementation review, generation of 5 directed `p1_*.s` edge-case stress tests, waveform rendering, and updating `docs/sections/phase1_notes.md`.
- **Output Summary:** Implemented combinational forwarding (`EX/MEM > MEM/WB`, `x0` protection) and 1-cycle load-use stalling in `rtl/hazard_unit.sv`, created 5 directed tests (`p1_fwd_priority.s`, `p1_x0_protection.s`, `p1_load_use_alu.s`, `p1_store_hazards.s`, `p1_jump_hazards.s`), and rendered `p1_sample_hazards.png` & `p1_fwd_priority.png`.
- **Verification/Corrections Made:** Rebuilt cleanly with Verilator 5.032 `-Wall` (0 warnings, `lint_off UNUSEDSIGNAL` removed), verified **7 / 7 PASS** against `sw/golden_model.py`, inspected exact forwarding/stall counts in `dump.vcd` (0 stalls on `lw x0`), and confirmed the benign 1-cycle conservative stall on `phase0_basic.s`.

---

## Phase 2: Exceptions & Branch Prediction

### Entry 2.1
- **Date:** 2026-12-21
- **Team Members:** Adham Mohamed Elsadiq (`Adham-M-elsadiq`) & Ahmed Wael Mohammed (`Euro-Max`)
- **Tool:** Google Antigravity
- **Prompt:** Playbook Prompts 2, 3, 4, and 5 — branch decode/evaluation (`id_stage.sv`, `ex_stage.sv`), 64-entry 2-bit BHT + tagged BTB (`branch_predictor.sv`), precise MEM-stage traps (`core_top.sv`), verification audit adding all-6-branch/shadow/illegal/misaligned tests, static vs. dynamic CPI comparison, and high-DPI waveforms.
- **Output Summary:** Verified Phase 2 RTL (0 warnings), authored `p2_branch_all6_shadow.s`, `p2_exc_illegal.s`, and `p2_exc_misaligned.s` alongside loop/demo benchmarks, rendered `p2_branch_predictor.png` & `p2_precise_exception.png`, and completed `docs/sections/phase2_notes.md`.
- **Verification/Corrections Made:** Verified **7 / 7 PASS** against `sw/golden_model.py` (`--trap-vector 0x100` for trap tests), checked `epc_q`, `cause_q`, and hardware performance counters (`perf_branches_q`, `perf_branch_mispredicts_q`) in `dump.vcd`, confirming **15.3% CPI speedup** (1.365 → 1.157) on `p2_benchmark_loop.s`.

---

## Phase 3: Memory Hierarchy (Caches & TLB)

### Entry 3.1
- **Date:** 2026-12-21
- **Team Members:** Kerolos Samir Khalil (`Kerolos-Samir-Karas`) & Mark Youssef Shawky (`Mark-155`)
- **Tool:** Google Antigravity
- **Prompt:** Playbook Prompts 2, 3, 4, and 5 — 2-way write-back cache (`rtl/cache.sv`), 8-entry LRU TLB + single-level PTW (`rtl/tlb.sv`), `mem_stall` integration (`if_stage.sv`, `mem_stage.sv`, `core_top.sv`), 9 directed `p3_*.s` locality/eviction/cross-stall tests, automated VCD counter extraction, and waveforms.
- **Output Summary:** Implemented caches, TLBs, PTW, and `mem_stall` priority integration, created 9 directed tests, extracted I/D-cache and i/dTLB hit rates + CPI impact, and generated `p3_dcache_miss_wb_hit.png` & `p3_tlb_miss_ptw_hit.png` alongside GTKWave captures.
- **Verification/Corrections Made:** Fixed Verilator `WIDTHEXPAND` lint warnings in `cache.sv` (0 warnings); adjusted immediate encodings in `p3_spatial_locality.s` for `golden_model.py`; caught and fixed an infinite-loop jump offset bug in `p3_jal_dcache_stall.s` (`24 → 48`); verified **11 / 11 PASS** against `sw/golden_model.py` and VCD counters.

---

## Bonus: Assertions & Functional Coverage + Final Integration

### Entry B.1
- **Date:** 2026-12-22
- **Team Members:** Muhammad Sameer Abdelhamid (`mhmd-sameer309`) & Adham Mohamed Elsadiq (`Adham-M-elsadiq`)
- **Tool:** Google Antigravity
- **Prompt:** Playbook Prompts 2–6 — Verilator assertions (`assert`) with evaluation/trigger/failure tracking across `rtl/core_top.sv`, `rtl/cache.sv`, and `rtl/tlb.sv`, 12 SystemVerilog `cover` points merged via `verilator_coverage` (`make verify_all`), automated reporting (`sw/gen_report.py`), full 23-test integration audit on `main`, and final LaTeX report + ZIP assembly.
- **Output Summary:** Implemented 16 assertions (`A1–D4`) and 12 `cover` points (`B_C1–D_C5`), `Makefile` targets (`verify_p0`–`verify_all`), `sw/gen_report.py`, `docs/bonus_coverage_report.md`, `docs/verification_report.md`, consolidated `docs/report_template.md`, and compiled `docs/EECG341_RV32I_Final_Report.pdf`.
- **Verification/Corrections Made:** Full 23-test regression on `tb/programs/p2_exc_illegal.s` caught a subtle edge case in assertion `C6` where `prev_trap_taken_q <= trap_taken_mem` was not gated by `&& !mem_stall` when an I-cache stall overlapped a trap; gating `prev_trap_taken_q <= trap_taken_mem && !mem_stall` and adding `cov_out` to `make clean` resolved it cleanly. Verified **23 / 23 PASS**, **0 Verilator warnings**, **16 / 16 assertions passing (0 failures)**, and **12 / 12 (100%) functional coverage** via `make verify_all`.
