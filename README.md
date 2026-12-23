# 5-Stage Pipelined RV32I Processor — Group Risk V (`[EECG341]`)

**Cairo University — Faculty of Engineering — Electronics & Electrical Communications Engineering (EECE)**  
**Course:** `[EECG341]` Advanced Processor Architecture  
**Supervised by:** Dr. Hossam Fahmy · **Teaching Assistant:** Eng. Hassan El-Menier  
**Group Name:** **Risk V**  
**Demo Video:** https://drive.google.com/drive/folders/112KXtp4wBEkyBsrM3g19jWR2ypJS7nb-?usp=drive_link

---

## Executive Verification Summary (`main`)

| Metric | Result | Details |
| :--- | :---: | :--- |
| **Full Phase 0–3 Regression** | **23 / 23 PASS** | 100% retirement match against `sw/golden_model.py` |
| **Verilator 5.032 `-Wall` Lint** | **0 Warnings** | Clean compilation across all 15 RTL modules |
| **Bonus Assertions (`assert`)** | **16 / 16 PASS** | `0` failures (`A1–A3`, `B1–B3`, `C1–C6`, `D1–D4`) |
| **Functional Coverage (`cover`)** | **12 / 12 HIT (100%)** | Merged via `verilator_coverage` (`make verify_all`) |

All phases enforce the unified pipeline control priority contract:  
`mem_stall` > `trap_taken_mem` > `redirect_ex` > `load_use_stall`.

---

## Group Members & Individual Contributions

| # | Full Name | ID | BN | Primary Contribution(s) |
| :---: | :--- | :---: | :---: | :--- |
| 1 | Adham Mohamed Elsadiq | 91240142 | 17 | Phase 0 (Baseline Check) & Phase 2 (Branches & Exceptions) |
| 2 | Radwa Ahmed Abd-Elsattar | 91240969 | 6 | Phase 1 (Forwarding & Load-Use Hazard Unit) |
| 3 | Ahmed Wael Mohammed | 91240930 | 16 | Phase 2 (2-Bit BHT+BTB Predictor & Precise Traps) |
| 4 | Kerolos Samir Khalil | 91240586 | 7 | Phase 3 (2-Way Caches, 8-Entry LRU TLBs & PTW) |
| 5 | Mark Youssef Shawky | 91240595 | 8 | Phase 3 (Memory Hierarchy Integration & Verification) |
| 6 | Muhammad Sameer Abdelhamid | 91240662 | 21 | Phase 4 / Bonus (Assertions & Functional Coverage) |

---

## Implemented Architecture by Phase

| Phase | Implemented Modules | Verification Scope & Highlights | Notes & AI Log |
| :--- | :--- | :--- | :--- |
| **Phase 0: Baseline Datapath** | Starter `rtl/*.sv` (unmodified) | 31-instruction hazard-free smoke test (`phase0_basic.s`, 21 retirements, 34 ideal cycles). | [phase0_notes.md](docs/sections/phase0_notes.md) |
| **Phase 1: Pipeline Hazards** | `rtl/hazard_unit.sv` | Full `EX/MEM` > `MEM/WB` forwarding, `x0` protection, 1-cycle load-use stalling; 5 directed `p1_*.s` tests (**7/7 PASS**). | [phase1_notes.md](docs/sections/phase1_notes.md) |
| **Phase 2: Branches & Exceptions** | `rtl/branch_predictor.sv`, `rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv` | All 6 RV32I branches, 64-entry 2-bit saturating BHT + tagged BTB (**15.3% CPI gain** on `p2_benchmark_loop.s`), precise MEM-stage traps (`ECALL`, illegal, misaligned); 6 directed `p2_*.s` tests (**7/7 PASS**). | [phase2_notes.md](docs/sections/phase2_notes.md) |
| **Phase 3: Memory Hierarchy** | `rtl/cache.sv`, `rtl/tlb.sv`, `rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv` | 512 B 2-way set-associative write-back I/D caches (LRU, `MEM_LATENCY=2`), 8-entry fully-associative LRU iTLB/dTLB + 3-cycle hardware PTW; 9 directed `p3_*.s` tests (**11/11 PASS**). | [phase3_notes.md](docs/sections/phase3_notes.md) |
| **Bonus: Assertions & Coverage** | `rtl/core_top.sv`, `rtl/cache.sv`, `rtl/tlb.sv`, `tb/tb_core.sv`, `sw/gen_report.py` | 16 Verilator `assert` invariants with eval/trigger/fail counters + 12 `cover` points merged via `verilator_coverage` (**16/16 PASS, 12/12 HIT**). | [bonus_notes.md](docs/sections/bonus_notes.md) · [verification_report.md](docs/verification_report.md) |

---

## Documentation & Reports

- **Final PDF Report:** [docs/EECG341_RV32I_Final_Report.pdf](docs/EECG341_RV32I_Final_Report.pdf) (LaTeX source in [docs/report/](docs/report/))
- **Consolidated Markdown Report:** [docs/report_template.md](docs/report_template.md)
- **Full Per-Phase Explicit AI Usage Log:** [docs/ai_log.md](docs/ai_log.md)
- **Bonus Verification & Coverage Report:** [docs/verification_report.md](docs/verification_report.md) · [docs/bonus_coverage_report.md](docs/bonus_coverage_report.md)

---

## Quick Start & Verification Commands

### Prerequisites
- **Verilator 5.0+** (verified on `5.032`), **Python 3**, `make`, and optionally `gtkwave` / VS Code VaporView.

### Run Single Directed Test
```bash
# Phase 0 baseline smoke test
make test PROGRAM=tb/programs/phase0_basic.s

# Phase 1 hazards
make test PROGRAM=tb/programs/p1_fwd_priority.s

# Phase 2 branch predictor & precise traps
make test PROGRAM=tb/programs/p2_benchmark_loop.s
make test PROGRAM=tb/programs/p2_exception_demo.s TRAP_VECTOR=0x100

# Phase 3 cache eviction & TLB walk
make test PROGRAM=tb/programs/p3_cache_eviction.s
make test PROGRAM=tb/programs/p3_tlb_walk.s
```

### Run Bonus Assertions & Functional Coverage Suite
```bash
# Single-phase verification targets
make verify_p0
make verify_p1
make verify_p2
make verify_p3

# Full merged suite (16/16 assertions, 12/12 functional coverage -> docs/verification_report.md)
make verify_all
```

### Inspect Waveforms & Clean Build Artifacts
```bash
gtkwave dump.vcd tb/view_phase3.gtkw
make clean
```

---

## Repository Layout

```text
eecg341-rv32i-core/
├── rtl/                        # 15 SystemVerilog RTL modules (Phases 0–3 + Bonus assertions/coverpoints)
├── tb/
│   ├── tb_core.sv              # Verilator testbench (dump.vcd, retire_log.txt, coverage/assertion export)
│   ├── view_pipeline.gtkw      # Phase 0–2 GTKWave preset
│   ├── view_phase3.gtkw        # Phase 3 cache/TLB GTKWave preset
│   └── programs/               # All 23 RV32I assembly verification programs (phase0, sample_*, p1_*, p2_*, p3_*)
├── sw/
│   ├── asm.py                  # Standalone RV32I assembler (.s -> .hex)
│   ├── golden_model.py         # Reference RV32I golden simulator
│   ├── run_test.py             # Cross-platform assemble + simulate + diff runner
│   └── gen_report.py           # Bonus assertion & coverage report generator
├── docs/
│   ├── EECG341_RV32I_Final_Report.pdf
│   ├── report/                 # LaTeX source (main.tex + sections/)
│   ├── report_template.md      # Consolidated Markdown report
│   ├── ai_log.md               # Full team Explicit AI Usage log (Phases 0–3 + Bonus + Playbook)
│   ├── verification_report.md  # Auto-generated Bonus verification summary
│   ├── bonus_coverage_report.md
│   ├── sections/               # Per-phase design notes & AI usage logs (phase0–phase3 + bonus)
│   └── figures/                # High-DPI waveforms and GTKWave captures
├── TEAM_RULES.md               # Git workflow & pipeline control priority contract
└── Makefile                    # Build, test, verify_p0..verify_all, and clean targets
```
