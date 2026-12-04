# Team Collaboration Rules (`eecg341-rv32i-core`)

To keep parallel work across Phases 1–3 clean and conflict-free, all team members must follow these rules.

---

## 1. Branching & Merge Order
* **Never commit directly to `main`.**
* Create and work on dedicated feature branches:
  * `phase1-hazards`
  * `phase2-branches`
  * `phase2-exceptions`
  * `phase3-mem`
* Always **rebase onto `origin/main`** before opening a PR / merging, and merge phases strictly in order:
  $$\text{Phase 0} \rightarrow \text{Phase 1} \rightarrow \text{Phase 2} \rightarrow \text{Phase 3}$$

---

## 2. File Ownership per Phase
Respect module and test ownership to avoid merge conflicts:

| Phase | Owned RTL Files | Owned Test Programs | Owned Docs |
| :--- | :--- | :--- | :--- |
| **Phase 1** | `rtl/hazard_unit.sv` *(+ hazard wiring in `rtl/core_top.sv`)* | `tb/programs/p1_*.s` | `docs/sections/phase1_notes.md` |
| **Phase 2** | `rtl/branch_predictor.sv` + branch/exception logic (`rtl/id_stage.sv`, `rtl/ex_stage.sv`, `rtl/core_top.sv`) | `tb/programs/p2_*.s` | `docs/sections/phase2_notes.md` |
| **Phase 3** | `rtl/cache.sv`, `rtl/tlb.sv` *(+ memory-hierarchy wiring in `rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv`)* | `tb/programs/p3_*.s` | `docs/sections/phase3_notes.md` |

---

## 3. Documentation & AI Usage Workflow
* **Never edit `docs/report_template.md` on parallel branches.**
* Log all design notes, verification tables, waveform references, and Explicit AI Usage entries in your phase file first:
  * `docs/sections/phase0_notes.md`
  * `docs/sections/phase1_notes.md`
  * `docs/sections/phase2_notes.md`
  * `docs/sections/phase3_notes.md`
* Consolidate `docs/sections/phase<X>_notes.md` into `docs/report_template.md` only during final report assembly.

---

## 4. Shared `rtl/core_top.sv` Control Priority Contract
When integrating stall and flush signals in `rtl/core_top.sv`, all phases must preserve this strict priority order (highest to lowest):

```text
mem_stall (Phase 3) > exception_flush / branch_flush (Phase 2) > load_use_stall (Phase 1)
```

* **`mem_stall` (Phase 3):** Freezes the pipeline across cache/TLB miss cycles (`resp_ready == 0`) so no state is lost or prematurely squashed.
* **`exception_flush` / `branch_flush` (Phase 2):** Redirects PC and squashes wrong-path instructions in `IF/ID` and `ID/EX` (and `EX/MEM` on precise exceptions as required) when the pipeline is not frozen by `mem_stall`.
* **`load_use_stall` (Phase 1):** Holds `IF` and `IF/ID` and inserts a 1-cycle bubble in `ID/EX` when neither `mem_stall` nor a higher-priority flush is active.

---

## 5. Clean Git Hygiene (Never Commit Generated Artifacts)
Never stage or commit build, simulation, or temporary outputs:
* `obj_dir/`
* `dump.vcd` (or any `*.vcd`)
* Generated `.hex` files
* `retire_log.txt`
* `golden_log.txt`

Run `make clean` before packaging the final submission ZIP.
