# Phase 3: Memory Hierarchy (Caches & TLB)

---

### 3.1 Design Summary
* **Cache (`rtl/cache.sv`):**
  * **Organization:** Configurable set-associative cache instantiated as **16 sets × 2 ways × 16-byte blocks (512 B total)** for both I-cache (`if_stage.sv`) and D-cache (`mem_stage.sv`), supporting `ASSOC=1` (direct-mapped) or `ASSOC=2` (2-way set-associative).
  * **Replacement & Write Policy:** True 1-bit per-set **LRU** replacement (`ASSOC=2`); **write-back, write-allocate** with per-line valid and dirty bits and sub-word (`sb`/`sh`/`sw`) write merging.
  * **Miss Handling & Backing Latency:** 0-cycle combinational hits; misses transition through `S_WRITEBACK` (4-word dirty line eviction when dirty) and `S_REFILL` (4-word line fill) against backing memory configured with `MEM_LATENCY = 2` cycles/beat.
  * **Counters:** `hit_count_q` and `miss_count_q` count once per CPU access (gated by `if_done_q` / `mem_done_q` in the stages so cross-stalls do not double-count).
* **TLB & Page Table Walker (`rtl/tlb.sv`):**
  * **Organization:** 8-entry fully-associative **iTLB** (`if_stage.sv`) and 8-entry fully-associative **dTLB** (`mem_stage.sv`) with `PAGE_BITS = 10` (1 KB pages across the 16 KB memory space, yielding 16 pages so >8-page traces exercise real capacity evictions), valid/RWX permission bits, and true age-based **LRU** replacement.
  * **Page-Table Walk:** `page_table_walker` models a single-level hardware page table (`PT_ENTRIES = 64`, `PTW_LATENCY = 3` cycles) initialized with identity PTEs (`VPN -> PPN`) on reset, pulsing `refill_en` to refill the TLB on misses.
* **Pipeline Integration (`rtl/if_stage.sv`, `rtl/mem_stage.sv`, `rtl/core_top.sv`):**
  * `mem_stall = icache_stall || dcache_stall` holds highest priority (`mem_stall > jump/branch_flush > load_use_stall`), freezing `IF`, `IF/ID`, `ID/EX`, and `EX/MEM`, capturing any retiring `MEM/WB` register write into matching `ID/EX` operands, and injecting a bubble into `MEM/WB` to prevent double-retirement in `tb/tb_core.sv`.

---

### 3.2 Verification Testbenches, Test Cases & Hit-Rate Measurements
All tests were compiled with Verilator 5.055 (0 RTL lint warnings) and verified against `sw/golden_model.py` (`PASS`):

| Test File / Trace | Access Pattern (Spatial / Temporal / Conflict) | I-Cache Hit Rate | D-Cache Hit Rate | iTLB Hit Rate | dTLB Hit Rate | Cycles / Retired (CPI) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `tb/programs/phase0_basic.s` | Baseline hazard-free smoke test (10 D-mem ops) | 74.3% (26/35) | 80.0% (8/10) | 97.1% (34/35) | 90.0% (9/10) | 134 / 31 (**4.32**) |
| `tb/programs/p3_spatial_locality.s` | Spatial + temporal locality + `sb`/`sh`/`lb`/`lbu`/`lh`/`lhu` | 74.1% (43/58) | 86.7% (13/15) | 98.3% (57/58) | 93.3% (14/15) | 198 / 54 (**3.67**) |
| `tb/programs/p3_cache_eviction.s` | 2-way Set 0 conflict (`0x1000`, `0x1100`, `0x1200`) + dirty writeback | 73.5% (36/49) | 25.0% (2/8) | 98.0% (48/49) | 87.5% (7/8) | 235 / 45 (**5.22**) |
| `tb/programs/p3_tlb_walk.s` | 10-page stride overflowing 8-entry dTLB + `jal` across I-cache | 74.7% (65/87) | 18.8% (3/16) | 98.9% (86/87) | 25.0% (4/16) | 510 / 81 (**6.30**) |

* Waveform screenshot placeholder(s):
  * `![Phase 3 Cache Miss & TLB Waveform](../figures/p3_mem_hierarchy.png)`
  * *Caption:* Capture from `dump.vcd` showing `mem_stall`, `dtlb_ptw_inst` walk/refill, and `dcache_inst` `S_WRITEBACK` / `S_REFILL` handshakes.

---

### 3.3 Explicit AI Usage (Phase 3)
* **Tool(s) Used:** Antigravity AI coding assistant
* **Prompts / Questions Asked:** Requested Phase 3 implementation of `rtl/cache.sv`, `rtl/tlb.sv`, pipeline `mem_stall` integration in `rtl/if_stage.sv`, `rtl/mem_stage.sv`, and `rtl/core_top.sv`, plus `tb/programs/p3_*.s` verification tests and `docs/sections/phase3_notes.md`.
* **AI Output Summary:** Generated the 2-way set-associative write-back cache, 8-entry LRU TLB + single-level page table walker, `mem_stall` freeze/bubble logic, three Phase 3 test programs, and measured counter tables.
* **Verification & Corrections:**
  * Fixed Verilator `WIDTHEXPAND` lint warnings in `rtl/cache.sv` (`mem_req_addr` width casting for `NUM_SETS == 1` branch) so `verilator --lint-only -Wall` reports zero RTL warnings.
  * Fixed `tb/programs/p3_spatial_locality.s` immediate values (`0xfb`, `0x8088`) to avoid an `OverflowError` in `sw/golden_model.py`'s `to_bytes()` on 32-bit sign-extended stores.
  * Verified all four programs (`phase0_basic.s`, `p3_spatial_locality.s`, `p3_cache_eviction.s`, `p3_tlb_walk.s`) pass 100% trace diff against `sw/golden_model.py` and cross-checked VCD performance counters (`hit_count_q`, `miss_count_q`) by hand.
