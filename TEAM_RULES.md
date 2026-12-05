# Team Collaboration Rules (`eecg341-rv32i-core`)

To keep parallel work across Phases 1–3 and Bonus clean and conflict-free, all team members must follow these rules.

---

## 1. Phase Ownership & Team Roster

| Phase | Scope | Owner(s) | ID | Sec | BN | GitHub |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- |
| **Phase 0** | Baseline Datapath Check | Adham Mohamed Elsadiq | 91240142 | 1 | 17 | `Adham-M-elsadiq` |
| **Phase 1** | Pipeline Hazards | Radwa Ahmed Abd-Elsattar | 91240969 | 2 | 6 | `Radwa-Ahmedx3` |
| **Phase 2** | Exceptions & Branch Prediction *(sub-tasks split flexibly between paired owners)* | Adham Mohamed Elsadiq<br>Ahmed Wael Mohammed | 91240142<br>91240930 | 1<br>1 | 17<br>16 | `Adham-M-elsadiq`<br>`Euro-Max` |
| **Phase 3** | Memory Hierarchy *(sub-tasks split flexibly between paired owners)* | Kerolos Samir Khalil<br>Mark Youssef Shawky | 91240586<br>91240595 | 3<br>3 | 7<br>8 | `Kerolos-Samir-Karas`<br>`Mark-155` |
| **Phase 4 / Bonus** | Assertions & Coverage | Muhammad Sameer Abdelhamid Abdelhay | 91240662 | 3 | 21 | `mhmd-sameer309` |

---

## 2. Branching & Merge Order
* **Never commit directly to `main`.**
* Create and work on dedicated phase branches (paired owners in Phase 2 and Phase 3 may work together on the phase branch or split sub-branches as needed):
  * Phase 1 (`phase1`)
  * Phase 2 (`phase2`)
  * Phase 3 (`phase3`)
  * Bonus (`bonus`)
* Always **rebase onto `origin/main`** before opening a PR / merging, and merge strictly in order:
  `Phase 0 (main) -> Phase 1 -> Phase 2 -> Phase 3 -> Bonus`

---

## 3. File Ownership per Phase
Respect module and test ownership to avoid merge conflicts:

| Phase | Owner(s) | Owned RTL / TB Files | Owned Test Programs | Owned Docs |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1** | Radwa Ahmed Abd-Elsattar | `rtl/hazard_unit.sv` *(+ hazard wiring in `rtl/core_top.sv`)* | `tb/programs/p1_*.s` | `docs/sections/phase1_notes.md` |
| **Phase 2** | Adham Mohamed Elsadiq & Ahmed Wael Mohammed | `rtl/branch_predictor.sv` + branch/exception logic (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`) | `tb/programs/p2_*.s` | `docs/sections/phase2_notes.md` |
| **Phase 3** | Kerolos Samir Khalil & Mark Youssef Shawky | `rtl/cache.sv`, `rtl/tlb.sv` *(+ memory-hierarchy wiring in `rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv`)* | `tb/programs/p3_*.s` | `docs/sections/phase3_notes.md` |
| **Phase 4 / Bonus** | Muhammad Sameer Abdelhamid Abdelhay | Verilator assertions (`assert` in `rtl/core_top.sv`) & functional coverage (`--coverage` in `tb/tb_core.sv` / `Makefile`) | Bonus coverage tests | Final `docs/report_template.md` assembly |

---

## 4. Documentation & AI Usage Workflow
* **Never edit `docs/report_template.md` on parallel branches.**
* Log all design notes, verification tables, waveform references, and Explicit AI Usage entries in your phase file first:
  * `docs/sections/phase0_notes.md`
  * `docs/sections/phase1_notes.md`
  * `docs/sections/phase2_notes.md`
  * `docs/sections/phase3_notes.md`
* Consolidate `docs/sections/phase<X>_notes.md` into `docs/report_template.md` only during final report assembly.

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
