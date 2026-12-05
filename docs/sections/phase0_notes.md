# Phase 0: Baseline Hazard-Free Datapath Verification

---

### 0.1 Design & Test Program Summary (`tb/programs/phase0_basic.s`)
* **Program Overview:** `tb/programs/phase0_basic.s` is a 31-instruction hazard-free RV32I smoke test targeting the unmodified 5-stage pipeline (`IF -> ID -> EX -> MEM -> WB`). It exercises:
  * **Register setup & upper immediate:** `addi` (`x1=15`, `x2=6`, `x4=0x55`) and `lui x3, 1` (`x3=0x00001000`, setting a valid word-aligned base inside the 16 KB `dmem` range `0x0000`–`0x3FFF`).
  * **Arithmetic & logic ALU ops:** `add` (`x5=0x15`), `sub` (`x6=0x09`), `and` (`x7=0x05`), `or` (`x8=0x0f`), and `xor` (`x9=0x5a`).
  * **Data memory access & load-use consumer check:** `sw` writes `x5`, `x6`, `x7`, `x9` to `0x1000`–`0x100c`; `lw` reads them back into `x10`–`x13`; `add x14, x10, x11` (`0x1e`) and `xor x15, x12, x13` (`0x5f`) consume loaded values and store results to `0x1010`–`0x1014`.
  * **Halt:** Terminates cleanly with `ebreak` at `PC = 0x00000078`.
* **Why 3-Cycle (`>= 3` Instruction / `nop`) Spacing Avoids Hazards:**
  * In the baseline `IF -> ID -> EX -> MEM -> WB` pipeline (`rtl/core_top.sv`), a producer instruction `I0` writes its destination register on the rising clock edge at the end of `WB` (4 cycles after `ID`).
  * Spacing every consumer instruction by at least **3 independent instructions or `nop`s** ensures the consumer reaches `ID` after `I0` has already updated `regfile.sv` (`regs[]`), eliminating RAW data hazards without needing `EX/MEM` or `MEM/WB` forwarding or load-use stalling.
  * Similarly, separating every `sw` from a matching `lw` by at least 3 instructions ensures the store commits to `dmem.sv` in `MEM` before the load reads the same address.

---

### 0.2 Verification Results & Waveforms
* **Command Run:** `make test PROGRAM=tb/programs/phase0_basic.s`
* **Build Status:** Clean Verilator 5.032 compilation with **0 Verilator warnings**.
* **Simulation & Golden-Model Check:**
  * Assembled 31 instructions into `tb/programs/phase0_basic.hex`.
  * `tb_core` retired `EBREAK` cleanly at `PC=0x00000078` after **34 cycles** (`360ns`).
  * **Status:** **`PASS`** — `tb/programs/phase0_basic.hex matches golden_model.py (21 retirements)` (15 non-`x0` register writes + 6 `sw` stores; 9 `nop`s write `x0` and are omitted from retirement logs, and `ebreak` halts simulation).

![Phase 0 Baseline Waveform (IF/ID)](../figures/phase0/p0_baseline.png)
*Caption: `dump.vcd` in WaveTrace showing reset release at `15 ns` followed by `IF/ID` instruction fetch and decode (`ifid_pc_q`, `ifid_instr_q`, `id_rs1_addr`, `id_rs2_addr`, `id_rd_addr`) with 1 instruction per cycle.*

![Phase 0 Baseline Waveform (EX/MEM/WB)](../figures/phase0/p0_baseline2.png)
*Caption: `dump.vcd` in WaveTrace showing `ID/EX`, `EX/MEM`, and `MEM/WB` pipeline progression (`idex_valid_q`, `exmem_alu_result_q`, `memwb_valid_q`, `memwb_rd_addr_q`) retiring `0x0F`, `0x06`, `0x55`, `0x1000`, `0x15`, `0x09`, `0x05`, `0x0F` cleanly without stalls or forwarding.*

---

### 0.3 Explicit AI Usage (Phase 0)
* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:**
  * Asked the agent to inspect `sw/asm.py`, data memory bounds, and `tb/programs/phase0_basic.s`, and author a hazard-free Phase 0 test covering `addi`, `add`, `sub`, `and`, `or`, `xor`, `sw`, `lw`, and `ebreak` with at least 3 independent instructions or `nop`s between every producer and consumer without modifying `rtl/` or `tb/tb_core.sv`.
  * Asked the agent to run `make test PROGRAM=tb/programs/phase0_basic.s`, confirm zero Verilator warnings, and explain `phase0_basic.hex` and `retire_log.txt`.
* **AI Output Summary:**
  * Generated `tb/programs/phase0_basic.s` (31 instructions exercising `addi`, `lui`, `add`, `sub`, `and`, `or`, `xor`, `sw`, `lw`, `nop`, `ebreak` within `dmem` addresses `0x1000`–`0x1014`).
  * Executed `make clean && make test PROGRAM=tb/programs/phase0_basic.s` and verified `PASS` against `sw/golden_model.py` with 21 matching retirements and 0 Verilator warnings.
* **Verification & Corrections:**
  * Confirmed via `git status --short` that no files in `rtl/` or `tb/tb_core.sv` were altered.
  * Verified every producer-consumer gap in `tb/programs/phase0_basic.s` is `>= 3` instructions/NOPs and cross-checked `retire_log.txt` against `golden_log.txt` and `dump.vcd` waveforms in WaveTrace/GTKWave.
