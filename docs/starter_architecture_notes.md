# Starter Architecture Notes (`eecg341-rv32i-core`)

Quick reference for the 5-stage in-order RV32I starter pipeline in `rtl/` and testbench in `tb/`.

---

## 1. Pipeline Overview (`rtl/core_top.sv`)

The processor implements a 5-stage pipeline (`IF → ID → EX → MEM → WB`) with four inter-stage register groups:

1. **IF (`if_stage_inst` → `ifid_*_q`)**
   - Fetches 32-bit instruction `if_instr` at `if_pc`.
   - Redirects on `jump_taken_ex` to `jump_target_ex`; freezes PC when `stall_if` is asserted.
   - **IF/ID Flush/Stall (`core_top.sv`):**
     - On `!rst_n` or `jump_taken_ex`: `ifid_valid_q <= 1'b0`, `ifid_pc_q <= 32'd0`, `ifid_instr_q <= 32'h0000_0013` (`NOP`).
     - Else if `!stall_id`: latches `ifid_valid_q <= 1'b1`, `ifid_pc_q <= if_pc`, `ifid_instr_q <= if_instr`.

2. **ID (`id_stage_inst` → `idex_*_q`)**
   - Decodes `ifid_instr_q` into `id_rs1_addr`, `id_rs2_addr`, `id_rd_addr`, `id_imm`, and `ctrl_t id_ctrl`, and reads register file (`id_rs1_data`, `id_rs2_data`) with WB-to-ID bypass (`wb_rd_addr`, `wb_rd_data`, `wb_rd_we`).
   - **ID/EX Flush/Bubble (`core_top.sv`):**
     - On `!rst_n` or `(jump_taken_ex || bubble_ex)`: clears `idex_valid_q <= 1'b0`, `idex_ctrl_q <= '0` (bubble), and zeroes address/data fields.
     - Else: latches `idex_valid_q <= ifid_valid_q`, `idex_ctrl_q <= ifid_valid_q ? id_ctrl : '0`, plus PC, register data, immediate, and `rs1`/`rs2`/`rd` addresses.

3. **EX (`ex_stage_inst` → `exmem_*_q`)**
   - Applies forwarding muxes (`fwd_a_sel`, `fwd_b_sel`) selecting between `idex_rs1_q`/`idex_rs2_q`, `exmem_fwd_data`, and `memwb_wb_data_q`:
     - `exmem_fwd_data = (exmem_ctrl_q.wb_sel == WB_PC4) ? exmem_pc4_q : exmem_alu_result_q`
   - Computes `ex_alu_result`, `ex_store_data`, `jump_target_ex`, and `jump_taken_ex`.
   - Latches `exmem_valid_q`, `exmem_ctrl_q`, `exmem_alu_result_q`, `exmem_store_data_q`, `exmem_pc4_q <= idex_pc_q + 32'd4`, and `exmem_rd_addr_q`.

4. **MEM (`mem_stage_inst` → `memwb_*_q`)**
   - Performs data memory access using `exmem_valid_q`, `exmem_ctrl_q`, `exmem_alu_result_q`, and `exmem_store_data_q`, returning `mem_rdata`.
   - Latches `memwb_*_q` signals (`memwb_valid_q`, `memwb_ctrl_q`, `memwb_alu_result_q`, `memwb_mem_rdata_q`, `memwb_pc4_q`, `memwb_rd_addr_q`, `memwb_store_addr_q`, `memwb_store_data_q`).

5. **WB (`wb_stage_inst`)**
   - Selects `memwb_wb_data_q` from `memwb_alu_result_q`, `memwb_mem_rdata_q`, or `memwb_pc4_q` via `memwb_ctrl_q.wb_sel`.
   - Drives register writeback: `wb_rd_addr = memwb_rd_addr_q`, `wb_rd_data = memwb_wb_data_q`, `wb_rd_we = memwb_valid_q && memwb_ctrl_q.reg_write`.

> **Testbench Hierarchical Contract (`tb/tb_core.sv`):**
> `tb_core.sv` directly inspects `dut.if_stage_inst.imem_inst.mem` (to load `+PROGRAM=.hex`) and `dut.memwb_valid_q`, `dut.memwb_ctrl_q`, `dut.memwb_rd_addr_q`, `dut.memwb_wb_data_q`, `dut.memwb_pc4_q`, `dut.memwb_store_addr_q`, `dut.memwb_store_data_q` (to log retirements to `retire_log.txt` and halt on `is_ebreak`). **Do not rename those signals without updating `tb/tb_core.sv`.**

---

## 2. Shared Types & Control Struct (`rtl/rv32i_pkg.sv`)

- **`alu_op_e` (`logic [3:0]`):** `ALU_ADD`, `ALU_SUB`, `ALU_AND`, `ALU_OR`, `ALU_XOR`, `ALU_SLL`, `ALU_SRL`, `ALU_SRA`, `ALU_SLT`, `ALU_SLTU`, `ALU_LUI`, `ALU_COPY_B`
- **`wb_sel_e` (`logic [1:0]`):** `WB_ALU`, `WB_MEM`, `WB_PC4`
- **`opa_sel_e` (`logic`):** `OP_A_RS1`, `OP_A_PC`
- **`opb_sel_e` (`logic`):** `OP_B_RS2`, `OP_B_IMM`
- **`ctrl_t` (`typedef struct packed`, `'0` = inert pipeline bubble):**
  - `logic reg_write`
  - `logic mem_read`
  - `logic mem_write`
  - `logic [1:0] mem_size` (`00`=byte, `01`=half, `10`=word)
  - `logic mem_unsigned`
  - `wb_sel_e wb_sel`
  - `opa_sel_e opa_sel`
  - `opb_sel_e opb_sel`
  - `alu_op_e alu_op`
  - `logic is_jump` (`JAL` / `JALR`)
  - `logic is_branch` (Phase 2: `BEQ/BNE/BLT/BGE/BLTU/BGEU`)
  - `logic [2:0] branch_funct3` (Phase 2)
  - `logic is_ecall` (Phase 2: `ECALL` exception)
  - `logic is_ebreak` (Clean simulation halt)
  - `logic illegal` (Phase 2: Illegal instruction exception)

---

## 3. Phase 1–3 Stub Module Port Lists

### Phase 1: `hazard_unit` (`rtl/hazard_unit.sv`)
Imports `rv32i_pkg::*`.
- **Inputs:**
  - `logic [4:0] id_rs1_addr`, `id_rs2_addr`
  - `logic [4:0] idex_rs1_addr`, `idex_rs2_addr`, `idex_rd_addr`, `logic idex_mem_read`
  - `logic [4:0] exmem_rd_addr`, `logic exmem_reg_write`
  - `logic [4:0] memwb_rd_addr`, `logic memwb_reg_write`
- **Outputs:**
  - `logic [1:0] fwd_a_sel`, `fwd_b_sel` (`2'b01` = EX/MEM priority over `2'b10` = MEM/WB; ignore `rd == 0`)
  - `logic stall_if`, `stall_id`, `bubble_ex` (assert 1 cycle on load-use hazard)

### Phase 2: `branch_predictor` (`rtl/branch_predictor.sv`)
Parameter: `int ENTRIES = 64`.
- **Inputs:** `logic clk`, `logic rst_n`, `logic [31:0] fetch_pc`, `logic update_en`, `logic [31:0] update_pc`, `logic update_taken`, `logic [31:0] update_target`
- **Outputs:** `logic pred_taken`, `logic [31:0] pred_target` (stub: `0`, `fetch_pc + 4`)

### Phase 3: `cache` (`rtl/cache.sv`)
Parameters: `int NUM_SETS = 16`, `int BLOCK_SIZE = 16`, `int ASSOC = 1`.
- **CPU-side:**
  - Inputs: `logic clk`, `logic rst_n`, `logic req_valid`, `logic req_we`, `logic [31:0] req_addr`, `logic [31:0] req_wdata`, `logic [1:0] req_size`
  - Outputs: `logic [31:0] resp_rdata`, `logic resp_ready`
- **Backing-memory side:**
  - Outputs: `logic mem_req_valid`, `logic mem_req_we`, `logic [31:0] mem_req_addr`, `logic [31:0] mem_req_wdata`
  - Inputs: `logic [31:0] mem_resp_rdata`, `logic mem_resp_ready`

### Phase 3: `tlb` (`rtl/tlb.sv`)
Parameters: `int ENTRIES = 8`, `int PAGE_BITS = 12` (4 KB pages).
- **Inputs:** `logic clk`, `logic rst_n`, `logic lookup_valid`, `logic [31:0] vaddr`, `logic refill_en`, `logic [31-PAGE_BITS:0] refill_vpn`, `logic [31-PAGE_BITS:0] refill_ppn`
- **Outputs:** `logic tlb_hit`, `logic [31:0] paddr` (stub: `lookup_valid`, `vaddr`)

---

## 4. Build & Verification Flow (`Makefile` & `tb/tb_core.sv`)

- **Verilator flags (`Makefile`):**
  `--binary --timing --trace --assert -Wall --timescale 1ns/1ps -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM --top-module tb_core --Mdir obj_dir`
- **Targets:**
  - `make build`: compiles `RTL_SRCS` (with `rtl/rv32i_pkg.sv` first) + `tb/tb_core.sv` into `obj_dir/Vtb_core`.
  - `make test PROGRAM=tb/programs/<file>.s [MAX_CYCLES=1000]`: runs `sw/run_test.py` (assembles `.s` → `.hex` via `sw/asm.py`, runs `obj_dir/Vtb_core` producing `dump.vcd` + `retire_log.txt`, runs `sw/golden_model.py` producing `golden_log.txt`, and diffs the retirement logs).
  - `make assemble PROGRAM=tb/programs/<file>.s`: assembles `.s` → `.hex`.
  - `make clean`: removes `obj_dir/`, `*.vcd`, `retire_log.txt`, `golden_log.txt`.
- **Retirement Log Format:**
  - `<pc_hex> R <rd_dec> <wdata_hex>` (register writes with `rd != 0`)
  - `<pc_hex> M <addr_hex> <data_hex> <size>` (memory stores)
