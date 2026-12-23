# Bonus Phase Report: Assertions & Functional Coverage

## 1. Overview
This bonus phase adds **16 Verilator-compatible assertions (`assert`)** with per-assertion **Evaluation / Triggered / Failure** tracking, **12 functional coverage points (`cover`)**, organized output under `cov_out/`, and automatic Markdown report generation via `sw/gen_report.py`.

---

## 2. Files Modified / Added

| File | Change Summary |
| :--- | :--- |
| `rtl/core_top.sv` | Added Phases 0–2 assertions (`A1–A3`, `B1–B3`, `C1–C6`), eval/trig/fail counters, and 7 `cover` points. |
| `rtl/cache.sv` | Added Phase 3 cache assertions (`D1–D3`), eval/trig/fail counters, and 3 `cover` points (hit, miss, replacement/refill). |
| `rtl/tlb.sv` | Added Phase 3 TLB assertion (`D4`), eval/trig/fail counters, and 2 `cover` points (hit, miss). |
| `tb/tb_core.sv` | Added `` `ifdef COVERAGE `` `final` block to write `cov_out/coverage.dat` and `cov_out/assertion_stats.csv`. |
| `sw/gen_report.py` | Parses `coverage.dat` and `assertion_stats.csv` and prints/saves neatly aligned tables to `docs/verification_report.md`. |
| `Makefile` | Added `coverage`, `coverage_clean`, `verify_p0`, `verify_p1`, `verify_p2`, `verify_p3`, and `verify_all` targets. |
| `.gitignore` | Ignores `cov_out/`, `cov_report/`, `cov_annotated/`, `*.dat`, `*.csv`, and `*:Zone.Identifier`. |
| `docs/verification_report.md` | Auto-generated final report with aligned tables. |

---

## 3. Assertions Implemented (16 / 16 Passing, 0 Failures)

### Phase 0 — Basic Datapath (`rtl/core_top.sv`)
- **`A1`** — Invalid instructions cannot assert `wb_rd_we` or `mem_read`/`mem_write`.
- **`A2`** — Register `x0` always reads `32'd0` on both register file read ports.
- **`A3`** — ALU operands `op_a` and `op_b` match `opa_sel` and `opb_sel`.

### Phase 1 — Forwarding & Hazard Handling (`rtl/core_top.sv`)
- **`B1`** — `EX/MEM` forwarding takes priority over `MEM/WB` when both match `rs1` or `rs2`.
- **`B2`** — Forwarding never occurs when the source register is `x0`.
- **`B3`** — Load-use dependencies trigger `stall_if && stall_id && bubble_ex`.

### Phase 2 — Branch Prediction & Exceptions (`rtl/core_top.sv`)
- **`C1`** — Flushed instructions after a trap cannot write to a register.
- **`C2`** — Signed branch comparisons (`BLT`, `BGE`) match `$signed` comparison.
- **`C3`** — Unsigned branch comparisons (`BLTU`, `BGEU`) match unsigned comparison.
- **`C4`** — BHT 2-bit counter saturates at `2'b11` and `2'b00` without wrapping.
- **`C5`** — Branch predictor update reflects the actual resolved branch outcome.
- **`C6`** — Younger instructions in `IF/ID`, `ID/EX`, and `EX/MEM` are flushed after an exception.

### Phase 3 — Cache & Virtual Memory (`rtl/cache.sv`, `rtl/tlb.sv`)
- **`D1`** — Cache hit on a word read returns the exact data from the matching way.
- **`D2`** — Cache miss in `S_IDLE` transitions to `S_WRITEBACK` or `S_REFILL`.
- **`D3`** — Cache replacement follows the LRU policy when both ways are valid.
- **`D4`** — TLB hit returns the correct physical address translation.

---

## 4. Functional Coverage Points (12 / 12 HIT)

| ID | File | Scenario |
| :--- | :--- | :--- |
| `B_C1` | `rtl/core_top.sv` | EX/MEM forwarding |
| `B_C2` | `rtl/core_top.sv` | MEM/WB forwarding |
| `B_C3` | `rtl/core_top.sv` | Load-use stall |
| `C_C1` | `rtl/core_top.sv` | Branch taken |
| `C_C2` | `rtl/core_top.sv` | Branch not-taken |
| `C_C3` | `rtl/core_top.sv` | Branch misprediction |
| `C_C4` | `rtl/core_top.sv` | Exception/trap |
| `D_C1` | `rtl/cache.sv` | Cache hit |
| `D_C2` | `rtl/cache.sv` | Cache miss |
| `D_C3` | `rtl/cache.sv` | Cache replacement / refill |
| `D_C4` | `rtl/tlb.sv` | TLB hit |
| `D_C5` | `rtl/tlb.sv` | TLB miss |

---

## 5. How to Run

```bash
# Single-phase verification
make verify_p0
make verify_p1
make verify_p2
make verify_p3

# Full merged verification (all 16 assertions + 12/12 functional coverage)
make verify_all

# Clean generated coverage/assertion files
make coverage_clean
```

Generated `.dat` and `.csv` artifacts are stored inside `cov_out/` (ignored by Git). The formatted final summary is automatically written to `docs/verification_report.md`.

---

## 6. Explicit AI Usage (Bonus)

* **Tool(s) Used:** Google Antigravity (following shared Playbook Prompts 2–6; see `docs/ai_log.md`).
* **Prompts / Questions Asked:** Requested design guidance and code review for adding Verilator-compatible clocked assertions (`assert`) with Evaluation/Triggered/Failure counters across Phases 0–3, SystemVerilog `cover` statements merged with `verilator_coverage`, automated Markdown report generation (`sw/gen_report.py`), and a full 23-test integration audit on `main`.
* **AI Output Summary:** Assisted with implementing 16 assertions (`A1–D4`) and 12 `cover` points (`B_C1–D_C5`) across `rtl/core_top.sv`, `rtl/cache.sv`, `rtl/tlb.sv`, and `tb/tb_core.sv`, plus `Makefile` verification targets (`verify_p0`–`verify_all`), `sw/gen_report.py`, and `docs/bonus_coverage_report.md`.
* **Verification & Corrections:** During full 23-test regression auditing across all Phase 0–3 programs, `tb/programs/p2_exc_illegal.s` caught a subtle edge case in assertion `C6`: `prev_trap_taken_q <= trap_taken_mem` was not gated by `&& !mem_stall`, causing a false assertion abort when an I-cache stall coincided with `trap_taken_mem` (where `mem_stall > trap_taken_mem` freezes the pipeline for that cycle). Gating `prev_trap_taken_q <= trap_taken_mem && !mem_stall` and adding `cov_out` to `make clean` resolved the issue cleanly; verified **23 / 23 PASS**, **0 Verilator warnings**, **16 / 16 assertions passing (0 failures)**, and **12 / 12 (100%) functional coverage** via `make verify_all`.
