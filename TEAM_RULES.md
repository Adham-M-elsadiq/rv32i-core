# Team Collaboration Rules (`eecg341-rv32i-core`)

To keep parallel work across Phases 1–3 and Bonus clean and conflict-free, all team members must follow these rules.

---

## 1. Team Roster & Assignments

| # | Full Name | ID | Sec | BN | GitHub | Branch | Role & Scope |
| :---: | :--- | :---: | :---: | :---: | :--- | :--- | :--- |
| 1 | Adham Mohamed Elsadiq | 91240142 | 1 | 17 | `Adham-M-elsadiq` | `phase2-branches` | Team Lead, Phase 0 Baseline, Integration, & Phase 2A Branch Execution + 2-Bit BHT/BTB |
| 2 | Radwa Ahmed Abd-Elsattar | 91240969 | 2 | 6 | `Radwa-Ahmedx3` | `phase1-hazards` | Phase 1 Pipeline Hazards — EX/MEM Forwarding & 1-Cycle Load-Use Stall (`rtl/hazard_unit.sv`) |
| 3 | Ahmed Wael Mohammed | 91240930 | 1 | 16 | `Euro-Max` | `phase2-exceptions` | Phase 2B Precise Exceptions, Trap Handler Redirect & Static vs. Dynamic CPI Analysis |
| 4 | Kerolos Samir Khalil | 91240586 | 3 | 7 | `Kerolos-Samir-Karas` | `phase3-tlb` | Phase 3A 4–8 Entry TLB & Single-Level Page Table Walker (`rtl/tlb.sv`) |
| 5 | Mark Youssef Shawky | 91240595 | 3 | 8 | `Mark-155` | `phase3-cache` | Phase 3B Direct-Mapped/2-Way Cache & Miss Stall Controller (`rtl/cache.sv`) |
| 6 | Muhammad Sameer Abdelhamid Abdelhay | 91240662 | 3 | 21 | `mhmd-sameer309` | `bonus-assertions` | Bonus Verilator Pipeline Assertions (`assert`), Functional Coverage (`--coverage`), & Final Report Assembly |

---

## 2. Branching & Merge Order
* **Never commit directly to `main`.**
* Create and work on dedicated feature branches:
  * `phase1-hazards`
  * `phase2-branches`
  * `phase2-exceptions`
  * `phase3-tlb`
  * `phase3-cache`
  * `bonus-assertions`
* Always **rebase onto `origin/main`** before opening a PR / merging, and merge strictly in order:
  `Phase 0 (main) -> phase1-hazards -> phase2-branches -> phase2-exceptions -> phase3-tlb -> phase3-cache -> bonus-assertions`

---

## 3. File Ownership per Phase
Respect module and test ownership to avoid merge conflicts:

| Phase / Track | Owner | Owned RTL / TB Files | Owned Test Programs | Owned Docs |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1** | Radwa Ahmed Abd-Elsattar | `rtl/hazard_unit.sv` *(+ hazard wiring in `rtl/core_top.sv`)* | `tb/programs/p1_*.s` | `docs/sections/phase1_notes.md` |
| **Phase 2A** | Adham Mohamed Elsadiq | `rtl/branch_predictor.sv` + branch decode/execute (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`) | `tb/programs/p2_*.s` | `docs/sections/phase2_notes.md` |
| **Phase 2B** | Ahmed Wael Mohammed | Exception detection, flush & trap redirect (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`) + CPI analysis | `tb/programs/p2_*.s` | `docs/sections/phase2_notes.md` |
| **Phase 3A** | Kerolos Samir Khalil | `rtl/tlb.sv` + TLB/walker integration | `tb/programs/p3_*.s` | `docs/sections/phase3_notes.md` |
| **Phase 3B** | Mark Youssef Shawky | `rtl/cache.sv` + cache/miss-stall integration (`rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv`) | `tb/programs/p3_*.s` | `docs/sections/phase3_notes.md` |
| **Bonus** | Muhammad Sameer Abdelhamid Abdelhay | Verilator assertions (`assert` in `rtl/core_top.sv`) & functional coverage (`--coverage` in `tb/tb_core.sv` / `Makefile`) | Bonus coverage tests | Final `docs/report_template.md` assembly |

---

## 4. Documentation & AI Usage Workflow
* **Never edit `docs/report_template.md` on parallel branches.**
* Log all design notes, verification tables, waveform references, and Explicit AI Usage entries in your phase file first:
  * `docs/sections/phase0_notes.md`
  * `docs/sections/phase1_notes.md`
  * `docs/sections/phase2_notes.md`
  * `docs/sections/phase3_notes.md`
* Consolidate `docs/sections/phase<X>_notes.md` into `docs/report_template.md` only during final report assembly on `bonus-assertions` / final integration.

---

## 5. Shared `rtl/core_top.sv` Control Priority Contract
When integrating stall and flush signals in `rtl/core_top.sv`, all phases must preserve this strict priority order (highest to lowest):

```text
mem_stall (Phase 3) > exception_flush / branch_flush (Phase 2) > load_use_stall (Phase 1)
```

* **`mem_stall` (Phase 3):** Freezes the pipeline across cache/TLB miss cycles (`resp_ready == 0`) so no state is lost or prematurely squashed.
* **`exception_flush` / `branch_flush` (Phase 2):** Redirects PC and squashes wrong-path instructions in `IF/ID` and `ID/EX` (and `EX/MEM` on precise exceptions as required) when the pipeline is not frozen by `mem_stall`.
* **`load_use_stall` (Phase 1):** Holds `IF` and `IF/ID` and inserts a 1-cycle bubble in `ID/EX` when neither `mem_stall` nor a higher-priority flush is active.

---

## 6. Clean Git Hygiene (Never Commit Generated Artifacts)
Never stage or commit build, simulation, or temporary outputs:
* `obj_dir/`
* `dump.vcd` (or any `*.vcd`)
* Generated `.hex` files
* `retire_log.txt`
* `golden_log.txt`

Run `make clean` before packaging the final submission ZIP.
