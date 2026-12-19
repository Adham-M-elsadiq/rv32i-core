# Phase 0: Baseline Hazard-Free Datapath Verification

---

### 0.1 Test Program Design (`tb/programs/phase0_basic.s`) & Baseline CPU Architecture

#### How the 5-Stage Pipelined RV32I CPU Works (`rtl/core_top.sv`)
The processor is an in-order, 32-bit **RV32I** scalar core split into five pipeline stages separated by four clocked pipeline registers (`ifid_*_q`, `idex_*_q`, `exmem_*_q`, `memwb_*_q`). On active-low reset (`rst_n == 0`), `PC` resets to `0x0000_0000`, `ifid_instr_q` resets to `32'h0000_0013` (`NOP = addi x0, x0, 0`), and every stage valid flag (`*_valid_q`) and control struct (`*_ctrl_q`) clears to `'0` (an inert bubble with no register or memory side effects).

1. **IF — Instruction Fetch (`rtl/if_stage.sv`, `rtl/imem.sv`):**
   * Holds the 32-bit program counter `pc_q` and performs combinational word-addressed instruction lookup in a 4096-word (`16 KB`) instruction memory (`imem_inst`).
   * Advances `pc_q <= pc_q + 4` on every rising clock edge unless redirected by `jump_taken_ex` (`pc_jump_target`) or held by `stall_if`.
   * Latches `ifid_valid_q`, `ifid_pc_q`, and `ifid_instr_q` into the **IF/ID** pipeline register.
2. **ID — Instruction Decode & Register Read (`rtl/id_stage.sv`, `rtl/regfile.sv`):**
   * Slices `opcode`, `funct3`, `funct7`, `rs1_addr` (`instr[19:15]`), `rs2_addr` (`instr[24:20]`), and `rd_addr` (`instr[11:7]`), sign-extends I/S/B/U/J immediates, and generates the packed `ctrl_t` control bundle ([rtl/rv32i_pkg.sv](../../rtl/rv32i_pkg.sv)).
   * Reads two 32-bit operands from `regfile_inst` (`32 × 32-bit`, `x0` hardwired to `0`). `regfile.sv` includes combinational **write-first WB-to-ID bypass** (`rd_we && rd_addr == rs*_addr`), resolving 3-cycle-spaced RAW dependencies on the same clock cycle.
   * Latches operands, PC, immediate, register indices, and `id_ctrl` into the **ID/EX** register (or clears to `'0` on `jump_taken_ex || bubble_ex`).
3. **EX — Execute (`rtl/ex_stage.sv`, `rtl/alu.sv`):**
   * Routes `idex_rs1_q` and `idex_rs2_q` through forwarding muxes (`fwd_a_sel`, `fwd_b_sel` — tied to `2'b00` in Phase 0 while `rtl/hazard_unit.sv` is an unmodified stub) to produce `rs1_fwd` and `rs2_fwd` (with `store_data = rs2_fwd`).
   * Selects ALU inputs (`OP_A_RS1` vs. `OP_A_PC`; `OP_B_RS2` vs. `OP_B_IMM`) and executes the 32-bit combinational ALU (`ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU`, `LUI`, `COPY_B`). Also resolves `JAL`/`JALR` targets.
   * Latches `exmem_valid_q`, `exmem_ctrl_q`, `exmem_alu_result_q`, `exmem_store_data_q`, `exmem_pc4_q` (`idex_pc_q + 4`), and `exmem_rd_addr_q` into **EX/MEM**.
4. **MEM — Data Memory Access (`rtl/mem_stage.sv`, `rtl/dmem.sv`):**
   * Connects to a byte-addressed, little-endian `16 KB` data memory (`0x0000`–`0x3FFF`) supporting byte, halfword, and word loads/stores with signed or zero extension (`mem_size`, `mem_unsigned`).
   * Reads are combinational; stores commit synchronously on `posedge clk` when `exmem_valid_q && exmem_ctrl_q.mem_write` is asserted.
   * Latches ALU result, `mem_rdata`, `pc4`, `rd_addr`, and store metadata into **MEM/WB**.
5. **WB — Writeback & Retirement (`rtl/wb_stage.sv`, `tb/tb_core.sv`):**
   * Selects `memwb_wb_data_q` via `memwb_ctrl_q.wb_sel` (`WB_ALU`, `WB_MEM`, or `WB_PC4`) and drives register file writeback (`wb_rd_we = memwb_valid_q && memwb_ctrl_q.reg_write`, ignoring writes to `x0`).
   * The self-checking testbench (`tb/tb_core.sv`) observes `memwb_*_q` on each rising edge, logs every non-`x0` register write (`R`) and store (`M`) to `retire_log.txt`, and halts cleanly when `memwb_ctrl_q.is_ebreak` retires.

```text
  +------+   IF/ID   +------+   ID/EX   +------+   EX/MEM  +------+   MEM/WB  +------+
  |  IF  | ========> |  ID  | ========> |  EX  | ========> |  MEM | ========> |  WB  |
  | imem |           | regf |           |  ALU |           | dmem |           | mux  |
  +------+           +------+           +------+           +------+           +------+
                        ^                                                        |
                        +----------- wb_rd_we / wb_rd_addr / wb_rd_data ---------+
```

#### Test Program Breakdown (`tb/programs/phase0_basic.s`)
`tb/programs/phase0_basic.s` is a **31-instruction** hazard-free RV32I smoke test designed to verify the unmodified starter datapath with zero branches, zero exceptions, and zero unresolved hazards:

| Section | PC Range | Instructions Exercised | Purpose & Expected Values |
| :--- | :--- | :--- | :--- |
| **1. Init & Upper Imm** | `0x0000`–`0x0010` | `addi`, `lui`, `nop` | Sets `x1 = 0x0F`, `x2 = 0x06`, `x4 = 0x55`, `x3 = 0x1000` (valid word-aligned base in `16 KB` `dmem`), plus 1 `nop` to guarantee a 3-instruction gap after `x2`. |
| **2. ALU Operations** | `0x0014`–`0x0024` | `add`, `sub`, `and`, `or`, `xor` | Computes `x5 = 0x15` (`15+6`), `x6 = 0x09` (`15-6`), `x7 = 0x05` (`0x0F & 0x55`), `x8 = 0x0F` (`0x0F | 0x06`), `x9 = 0x5A` (`0x0F ^ 0x55`). |
| **3. Data Stores** | `0x0028`–`0x0034` | `sw` (×4) | Writes `x5`, `x6`, `x7`, `x9` to `dmem[0x1000..0x100C]`, each spaced ≥3 instructions after its ALU producer. |
| **4. Data Loads** | `0x0038`–`0x0048` | `lw` (×4), `nop` | Reads `0x1000..0x100C` back into `x10 = 0x15`, `x11 = 0x09`, `x12 = 0x05`, `x13 = 0x5A`, each spaced ≥3 instructions after its matching `sw`. |
| **5. Load Consumers & Halt** | `0x004C`–`0x0078` | `add`, `xor`, `sw` (×2), `nop` (×7), `ebreak` | Consumes loaded values (`x14 = x10 + x11 = 0x1E`, `x15 = x12 ^ x13 = 0x5F`), stores them to `0x1010` and `0x1014`, and halts cleanly with `ebreak` at `PC = 0x00000078`. |

#### Why ≥3-Instruction Spacing Guarantees Hazard-Free Execution
* **Register RAW avoidance:** A producer instruction in `ID` at Cycle `T` reaches `WB` at Cycle `T+3` (where `regfile.sv`'s internal WB-to-ID bypass makes the new value visible) and commits into `regs[]` on the `T+3 -> T+4` edge. Placing **at least 3 independent instructions or `nop`s** between every write and subsequent read guarantees the consumer never needs `EX/MEM` (`fwd_*_sel = 2'b01`), `MEM/WB` (`2'b10`), or load-use stalling.
* **Memory RAW avoidance:** Every `sw` commits to `dmem.sv` at the end of `MEM` (Cycle `T+2`). Separating each `sw` from a matching `lw` by ≥3 instructions ensures the store completes before the load reaches `MEM`.

---

### 0.2 Verification Results & Waveforms

* **Command Run:** `make test PROGRAM=tb/programs/phase0_basic.s`
* **Build Status:** Clean **Verilator 5.032** compilation with **0 Verilator warnings** (`-Wall`) on completely unmodified `rtl/`.
* **Simulation & Golden-Model Check:**
  * `sw/asm.py` assembled **31 instructions** into `tb/programs/phase0_basic.hex`.
  * `tb_core` retired `EBREAK` cleanly at `PC = 0x00000078` after **34 cycles** (`360 ns`).
  * **Outcome:** **`PASS`** — `tb/programs/phase0_basic.hex matches golden_model.py (21 retirements)` *(15 non-`x0` register writes + 6 `sw` stores; 9 `nop`s write `x0` and are omitted from retirement logs; `ebreak` halts simulation)*.
* **Reusable Waveform Views:** Added [tb/view_pipeline.gtkw](../../tb/view_pipeline.gtkw) (GTKWave) and [tb/view_pipeline.vaporview.json](../../tb/view_pipeline.vaporview.json) (VS Code VaporView) organizing all 6 pipeline signal groups (`Timing`, `IF_to_ID`, `ID_to_EX`, `EX_to_MEM`, `WB_Result`, `Phase1_Hazards`).

#### Cycle-by-Cycle Pipeline Trace (Cycles 1–20, Extracted from `dump.vcd`)
Tracing the very first instruction **`addi x1, x0, 15` (`0x00F00093`)** diagonally across Cycles 1–4 confirms exact 5-stage pipeline progression:
* **Cycle 1 (`15 ns`):** Fetched into `IF/ID` (`ifid_pc_q = 0x0000`, `ifid_instr_q = 0x00F00093`).
* **Cycle 2 (`25 ns`):** Decoded into `ID/EX` (`idex_valid_q = 1`, `idex_rd_addr_q = 1`).
* **Cycle 3 (`35 ns`):** Executed into `EX/MEM` (`exmem_valid_q = 1`, `exmem_alu_result_q = 0x000F`).
* **Cycle 4 (`45 ns`):** Retired in `WB` (`wb_rd_we = 1`, `wb_rd_addr = 1`, `wb_rd_data = 0x000F`).

| Cycle | Time (ns) | `ifid_pc_q` | `ifid_instr_q` | `idex_rd_addr_q` | `exmem_alu_result_q` | `wb_rd_we` | `wb_rd_addr` | `wb_rd_data` |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1 | 15 | `0x00000000` | `0x00f00093` | 0 (-) | `0x00000000` (-) | 0 | 0 | `0x00000000` |
| 2 | 25 | `0x00000004` | `0x00600113` | 1 (v) | `0x00000000` (-) | 0 | 0 | `0x00000000` |
| 3 | 35 | `0x00000008` | `0x05500213` | 2 (v) | `0x0000000f` (v) | 0 | 0 | `0x00000000` |
| 4 | 45 | `0x0000000c` | `0x000011b7` | 4 (v) | `0x00000006` (v) | 1 | 1 | `0x0000000f` |
| 5 | 55 | `0x00000010` | `0x00000013` | 3 (v) | `0x00000055` (v) | 1 | 2 | `0x00000006` |
| 6 | 65 | `0x00000014` | `0x002082b3` | 0 (v) | `0x00001000` (v) | 1 | 4 | `0x00000055` |
| 7 | 75 | `0x00000018` | `0x40208333` | 5 (v) | `0x00000000` (v) | 1 | 3 | `0x00001000` |
| 8 | 85 | `0x0000001c` | `0x0040f3b3` | 6 (v) | `0x00000015` (v) | 1 | 0 | `0x00000000` |
| 9 | 95 | `0x00000020` | `0x0020e433` | 7 (v) | `0x00000009` (v) | 1 | 5 | `0x00000015` |
| 10 | 105 | `0x00000024` | `0x0040c4b3` | 8 (v) | `0x00000005` (v) | 1 | 6 | `0x00000009` |
| 11 | 115 | `0x00000028` | `0x0051a023` | 9 (v) | `0x0000000f` (v) | 1 | 7 | `0x00000005` |
| 12 | 125 | `0x0000002c` | `0x0061a223` | 0 (v) | `0x0000005a` (v) | 1 | 8 | `0x0000000f` |
| 13 | 135 | `0x00000030` | `0x0071a423` | 4 (v) | `0x00001000` (v) | 1 | 9 | `0x0000005a` |
| 14 | 145 | `0x00000034` | `0x0091a623` | 8 (v) | `0x00001004` (v) | 0 | 0 | `0x00001000` |
| 15 | 155 | `0x00000038` | `0x0001a503` | 12 (v) | `0x00001008` (v) | 0 | 4 | `0x00001004` |
| 16 | 165 | `0x0000003c` | `0x0041a583` | 10 (v) | `0x0000100c` (v) | 0 | 8 | `0x00001008` |
| 17 | 175 | `0x00000040` | `0x0081a603` | 11 (v) | `0x00001000` (v) | 0 | 12 | `0x0000100c` |
| 18 | 185 | `0x00000044` | `0x00c1a683` | 12 (v) | `0x00001004` (v) | 1 | 10 | `0x00000015` |
| 19 | 195 | `0x00000048` | `0x00000013` | 13 (v) | `0x00001008` (v) | 1 | 11 | `0x00000009` |
| 20 | 205 | `0x0000004c` | `0x00b50733` | 0 (v) | `0x0000100c` (v) | 1 | 12 | `0x00000005` |

*(Note: During Cycles 12–15, S-type `sw` instructions encode `imm[4:0]` in bits `[11:7]` so `idex_rd_addr_q` displays `0, 4, 8, 12`, while `wb_rd_we = 0` in Cycles 14–17 confirms no register writeback occurs.)*

#### Pipeline Waveforms (`dump.vcd`)

![Phase 0 Pipeline Waveform (Cycles 1–20)](../figures/phase0/p0_pipeline_c1_20.png)
*Caption: `dump.vcd` rendered across Reset (`5 ns`) and Cycles 1–20 (`15 ns`–`205 ns`), showing `clk`/`rst_n`, `IF_to_ID` (`ifid_valid_q`, `ifid_pc_q`, `ifid_instr_q`), `ID_to_EX` (`idex_valid_q`, `idex_rd_addr_q`), `EX_to_MEM` (`exmem_valid_q`, `exmem_alu_result_q`), `WB_Result` (`wb_rd_we`, `wb_rd_addr`, `wb_rd_data`), and inactive `Phase1_Hazards` (`fwd_a_sel = 00`, `fwd_b_sel = 00`, `stall_if = stall_id = bubble_ex = 0`). Diagonal flow cleanly verifies `addi x1, x0, 15` (`C1–C4`), ALU ops (`C6–C13`), stores to `0x1000..0x100C` (`C13–C17`), and loads back into `x10..x12` (`C18–C20`).*

![Phase 0 Full Pipeline Waveform (Cycles 1–35)](../figures/phase0/p0_pipeline_full.png)
*Caption: Complete `phase0_basic.s` execution from Reset through `ebreak` retirement at `PC = 0x00000078` (`355 ns`), confirming clean `x14 = 0x001E`, `x15 = 0x005F` writebacks, final stores to `0x1010`/`0x1014`, and zero stalls or forwarding throughout.*

---

### 0.3 Explicit AI Usage (Phase 0)

* **Tool(s) Used:** Google Antigravity
* **Prompts / Questions Asked:**
  1. Asked the agent to inspect `sw/asm.py`, `rtl/dmem.sv` bounds, and `tb/programs/phase0_basic.s`, then author a hazard-free Phase 0 test covering `addi`, `lui`, `add`, `sub`, `and`, `or`, `xor`, `sw`, `lw`, and `ebreak` with ≥3 independent instructions/`nop`s between every producer and consumer without editing `rtl/` or `tb/tb_core.sv`.
  2. Asked the agent to re-simulate `tb/programs/phase0_basic.s`, inspect the `dump.vcd` hierarchy under `tb_core.dut`, generate organized pipeline waveform views (`tb/view_pipeline.gtkw` and `tb/view_pipeline.vaporview.json`), extract a cycle-by-cycle verification table for Cycles 1–20, render crisp high-DPI PNG waveforms for documentation, and expand `docs/sections/phase0_notes.md` with full baseline CPU architecture details.
* **AI Output Summary:**
  * Authored `tb/programs/phase0_basic.s` (31 instructions targeting `dmem` addresses `0x1000`–`0x1014`).
  * Ran `make test PROGRAM=tb/programs/phase0_basic.s` and parsed `dump.vcd` to generate the Cycles 1–20 state table, waveform view configs (`tb/view_pipeline.gtkw`, `tb/view_pipeline.vaporview.json`), and high-DPI PNG pipeline diagrams (`p0_pipeline_c1_20.png`, `p0_pipeline_full.png`).
  * Documented the 5-stage RV32I starter architecture (`if_stage`, `id_stage`, `ex_stage`, `mem_stage`, `wb_stage`, `regfile`, `alu`, `dmem`) and verification evidence in `docs/sections/phase0_notes.md`.
* **Verification & Corrections:**
  * Verified via `git status` and `git diff` that **zero RTL files** (`rtl/*`) and `tb/tb_core.sv` were modified.
  * Confirmed `make test PROGRAM=tb/programs/phase0_basic.s` outputs **`PASS`** against `sw/golden_model.py` (`21` retirements, `34` cycles, `0` Verilator warnings).
  * Cross-checked every row of the Cycles 1–20 table and rendered PNG waveforms against `dump.vcd` in VaporView and `retire_log.txt`/`golden_log.txt`, and replaced older cropped WaveTrace screenshots with full 6-group high-DPI PNG pipeline waveforms.
