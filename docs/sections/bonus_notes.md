# Bonus Phase Notes: Assertions & Functional Coverage

## 4.1 Pipeline Invariants & Assertions (`rtl/core_top.sv`, `rtl/cache.sv`, `rtl/tlb.sv`)

Implemented **16 Verilator-compatible clocked immediate assertions (`assert`)** compiled cleanly with Verilator 5.032 `--assert -Wall` (**0 warnings**), tracking **Evaluations**, **Triggered** counts (proving non-vacuous activation), and **Failures**, exported to `cov_out/assertion_stats.csv` via a `` `ifdef COVERAGE `` `final` block in `tb/tb_core.sv` and summarized automatically by `sw/gen_report.py` into `docs/verification_report.md`.

| ID | Module | Pipeline Invariant Checked (`assert`) | Evals | Trig. | Fails | Status |
| :---: | :--- | :--- | ---: | ---: | ---: | :---: |
| `A1` | `core_top.sv` | Invalid instructions cannot assert `wb_rd_we` or `mem_read`/`mem_write` | 781 | 631 | 0 | **PASS** |
| `A2` | `core_top.sv` | Register `x0` always reads `32'd0` on both regfile read ports | 781 | 606 | 0 | **PASS** |
| `A3` | `core_top.sv` | ALU operands `op_a` and `op_b` match `opa_sel` and `opb_sel` | 781 | 619 | 0 | **PASS** |
| `B1` | `core_top.sv` | `EX/MEM` forwarding takes priority over `MEM/WB` on `rs1`/`rs2` | 781 | 3 | 0 | **PASS** |
| `B2` | `core_top.sv` | Forwarding never occurs when source register is `x0` | 781 | 424 | 0 | **PASS** |
| `B3` | `core_top.sv` | Load-use dependencies trigger `stall_if && stall_id && bubble_ex` | 781 | 15 | 0 | **PASS** |
| `C1` | `core_top.sv` | Flushed instruction after a committed trap cannot write a register | 781 | 1 | 0 | **PASS** |
| `C2` | `core_top.sv` | Signed branch comparisons (`BLT`/`BGE`) match `$signed` reference | 781 | 26 | 0 | **PASS** |
| `C3` | `core_top.sv` | Unsigned branch comparisons (`BLTU`/`BGEU`) match unsigned reference | 781 | 11 | 0 | **PASS** |
| `C4` | `core_top.sv` | BHT 2-bit counter saturates at `2'b11`/`2'b00` without wrap-around | 781 | 2 | 0 | **PASS** |
| `C5` | `core_top.sv` | Branch predictor update matches resolved branch/jump outcome | 781 | 16 | 0 | **PASS** |
| `C6` | `core_top.sv` | Younger `IF/ID`, `ID/EX`, and `EX/MEM` slots flushed after exception | 781 | 1 | 0 | **PASS** |
| `D1` | `cache.sv` | Cache hit on word read returns exact data from matching way | 1562 | 160 | 0 | **PASS** |
| `D2` | `cache.sv` | Cache miss in `S_IDLE` transitions to `S_WRITEBACK` or `S_REFILL` | 1562 | 57 | 0 | **PASS** |
| `D3` | `cache.sv` | Cache replacement victim follows LRU when both ways are valid | 1562 | 4 | 0 | **PASS** |
| `D4` | `tlb.sv` | TLB hit returns exact physical address `{ppn_q[hit_idx], offset}` | 1562 | 222 | 0 | **PASS** |

---

## 4.2 Functional Coverage Results (`--coverage` & `verilator_coverage`)

Instrumented **12 Verilator `cover` points** across `rtl/core_top.sv` (7), `rtl/cache.sv` (3), and `rtl/tlb.sv` (2), merged across representative Phase 1–3 workloads via `make verify_all`:

| ID | Phase | Module | Functional Coverage Scenario (`cover`) | Hits | Status |
| :---: | :--- | :--- | :--- | ---: | :---: |
| `B_C1` | Phase 1 | `core_top.sv` | `EX/MEM` forwarding | 58 | **HIT** |
| `B_C2` | Phase 1 | `core_top.sv` | `MEM/WB` forwarding | 6 | **HIT** |
| `B_C3` | Phase 1 | `core_top.sv` | 1-cycle load-use stall | 1 | **HIT** |
| `C_C1` | Phase 2 | `core_top.sv` | Branch / jump taken | 11 | **HIT** |
| `C_C2` | Phase 2 | `core_top.sv` | Branch not-taken | 5 | **HIT** |
| `C_C3` | Phase 2 | `core_top.sv` | Branch misprediction | 9 | **HIT** |
| `C_C4` | Phase 2 | `core_top.sv` | Precise exception / trap commit | 1 | **HIT** |
| `D_C1` | Phase 3 | `cache.sv` | Cache hit | 163 | **HIT** |
| `D_C2` | Phase 3 | `cache.sv` | Cache miss | 59 | **HIT** |
| `D_C3` | Phase 3 | `cache.sv` | Cache replacement / refill beat | 228 | **HIT** |
| `D_C4` | Phase 3 | `tlb.sv` | TLB hit | 222 | **HIT** |
| `D_C5` | Phase 3 | `tlb.sv` | TLB miss | 55 | **HIT** |
| | | | **TOTAL FUNCTIONAL COVERAGE (`make verify_all`)** | **12 / 12** | **100% HIT** |

---

## 4.3 Explicit AI Usage (Bonus)

* **Tool(s) Used:** Google Antigravity (following shared Playbook Prompts 2–6; see `docs/ai_log.md`).
* **Prompts / Questions Asked:** Requested design guidance and code review for adding Verilator-compatible clocked assertions (`assert`) with non-vacuous evaluation/trigger tracking across Phases 0–3, SystemVerilog `cover` points with `VerilatedCov::write` and `verilator_coverage` merging, automated Markdown report generation (`sw/gen_report.py`), and a full 23-test integration audit on `main`.
* **AI Output Summary:** Assisted with implementing 16 assertions (`A1–D4`) and 12 `cover` points (`B_C1–D_C5`) across `rtl/core_top.sv`, `rtl/cache.sv`, `rtl/tlb.sv`, and `tb/tb_core.sv`, plus `Makefile` verification targets (`verify_p0`–`verify_all`), `sw/gen_report.py`, and `docs/bonus_coverage_report.md`.
* **Verification & Corrections:** During full 23-test integration auditing across all Phase 0–3 programs, `tb/programs/p2_exc_illegal.s` caught a subtle edge case in assertion `C6`: `prev_trap_taken_q <= trap_taken_mem` was not gated by `&& !mem_stall`, causing a false assertion abort when an I-cache miss coincided with `trap_taken_mem` (where `mem_stall > trap_taken_mem` freezes the pipeline for that cycle). Gating `prev_trap_taken_q <= trap_taken_mem && !mem_stall` and adding `cov_out` to `make clean` resolved the issue cleanly; verified **23 / 23 PASS**, **0 Verilator warnings**, **16 / 16 assertions passing (0 failures)**, and **12 / 12 (100%) functional coverage** via `make verify_all`.
