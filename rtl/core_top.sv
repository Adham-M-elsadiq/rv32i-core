// ============================================================
// core_top.sv — 5-stage in-order RV32I pipeline top level.
//
// Integrated Phases 0–3:
//   - Phase 1: Full EX/MEM & MEM/WB forwarding + 1-cycle load-use stall
//   - Phase 2: Conditional branches, 64-entry 2-bit BHT + tagged BTB,
//              and precise MEM-stage synchronous exceptions (epc/cause)
//   - Phase 3: 8-entry iTLB/dTLB + single-level PTW and 2-way
//              set-associative I-cache / write-back D-cache
//   - Priority contract:
//       mem_stall > trap_taken_mem > redirect_ex > load_use_stall
//
// Retirement is observed by tb/tb_core.sv via hierarchical
// references into the MEM/WB registers (memwb_*_q). Do not
// rename those signals without updating tb/tb_core.sv.
// ============================================================
module core_top import rv32i_pkg::*; #(
    parameter logic [31:0] TRAP_VECTOR = 32'h0000_0100
) (
    input logic clk,
    input logic rst_n
);

  // ================= IF + Branch Predictor + I-Cache/iTLB =================
  logic [31:0] if_pc, if_instr;
  logic        stall_if, stall_id, bubble_ex;
  logic        icache_stall, dcache_stall, mem_stall;
  logic        pred_taken_if;
  logic [31:0] pred_target_if;

  logic        trap_taken_mem;
  logic        redirect_ex;
  logic [31:0] redirect_target_ex;

  logic        if_pc_redirect;
  logic [31:0] if_pc_target;
  logic        load_use_hold_if;

  assign mem_stall = icache_stall || dcache_stall;

  // Next-PC redirect priority (when not frozen by mem_stall):
  //   trap_taken_mem (MEM) > redirect_ex (EX) > speculative BTB+BHT (IF)
  assign if_pc_redirect   = trap_taken_mem || redirect_ex || (!stall_if && pred_taken_if);
  assign if_pc_target     = trap_taken_mem ? TRAP_VECTOR :
                            (redirect_ex   ? redirect_target_ex : pred_target_if);
  assign load_use_hold_if = stall_if && !trap_taken_mem && !redirect_ex;

  if_stage if_stage_inst (
      .clk           (clk),
      .rst_n         (rst_n),
      .stall         (mem_stall || load_use_hold_if),
      .ext_stall     (dcache_stall || load_use_hold_if),
      .pc_sel_jump   (if_pc_redirect && !mem_stall),
      .pc_jump_target(if_pc_target),
      .pc_out        (if_pc),
      .instr_out     (if_instr),
      .imem_stall    (icache_stall)
  );

  logic        bp_update_en;
  logic [31:0] bp_update_pc;
  logic        bp_update_taken;
  logic [31:0] bp_update_target;

  branch_predictor #(.ENTRIES(64)) branch_predictor_inst (
      .clk          (clk),
      .rst_n        (rst_n),
      .fetch_pc     (if_pc),
      .pred_taken   (pred_taken_if),
      .pred_target  (pred_target_if),
      .update_en    (bp_update_en),
      .update_pc    (bp_update_pc),
      .update_taken (bp_update_taken),
      .update_target(bp_update_target)
  );

  // ============== IF/ID register ==============
  logic        ifid_valid_q;
  logic [31:0] ifid_pc_q, ifid_instr_q;
  logic        ifid_pred_taken_q;
  logic [31:0] ifid_pred_target_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ifid_valid_q       <= 1'b0;
      ifid_pc_q          <= 32'd0;
      ifid_instr_q       <= 32'h0000_0013; // NOP
      ifid_pred_taken_q  <= 1'b0;
      ifid_pred_target_q <= 32'd0;
    end else if (mem_stall) begin
      // Phase 3 highest priority: freeze IF/ID across memory-hierarchy stalls
    end else if (trap_taken_mem || redirect_ex) begin
      // Phase 2 flush: squash wrong-path IF/ID slot on trap or EX mispredict/jump
      ifid_valid_q       <= 1'b0;
      ifid_pc_q          <= 32'd0;
      ifid_instr_q       <= 32'h0000_0013;
      ifid_pred_taken_q  <= 1'b0;
      ifid_pred_target_q <= 32'd0;
    end else if (!stall_id) begin
      ifid_valid_q       <= 1'b1;
      ifid_pc_q          <= if_pc;
      ifid_instr_q       <= if_instr;
      ifid_pred_taken_q  <= pred_taken_if;
      ifid_pred_target_q <= pred_target_if;
    end
  end

  // ================= ID =================
  logic [4:0]  id_rs1_addr, id_rs2_addr, id_rd_addr;
  logic [31:0] id_rs1_data, id_rs2_data, id_imm;
  ctrl_t       id_ctrl;

  logic [4:0]  wb_rd_addr;
  logic [31:0] wb_rd_data;
  logic        wb_rd_we;

  id_stage id_stage_inst (
      .clk       (clk),
      .instr     (ifid_instr_q),
      .wb_rd_addr(wb_rd_addr),
      .wb_rd_data(wb_rd_data),
      .wb_rd_we  (wb_rd_we),
      .rs1_addr  (id_rs1_addr),
      .rs2_addr  (id_rs2_addr),
      .rd_addr   (id_rd_addr),
      .rs1_data  (id_rs1_data),
      .rs2_data  (id_rs2_data),
      .imm       (id_imm),
      .ctrl      (id_ctrl)
  );

  // ============== ID/EX register ==============
  logic        idex_valid_q;
  logic [31:0] idex_pc_q, idex_rs1_q, idex_rs2_q, idex_imm_q;
  logic [4:0]  idex_rs1_addr_q, idex_rs2_addr_q, idex_rd_addr_q;
  ctrl_t       idex_ctrl_q;
  logic        idex_pred_taken_q;
  logic [31:0] idex_pred_target_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      idex_valid_q       <= 1'b0;
      idex_ctrl_q        <= '0;
      idex_pc_q          <= 32'd0;
      idex_rs1_q         <= 32'd0;
      idex_rs2_q         <= 32'd0;
      idex_imm_q         <= 32'd0;
      idex_rs1_addr_q    <= 5'd0;
      idex_rs2_addr_q    <= 5'd0;
      idex_rd_addr_q     <= 5'd0;
      idex_pred_taken_q  <= 1'b0;
      idex_pred_target_q <= 32'd0;
    end else if (mem_stall) begin
      // Hold ID/EX during mem_stall; capture retiring MEM/WB write before WB turns to bubble
      if (wb_rd_we && (wb_rd_addr != 5'd0)) begin
        if (idex_rs1_addr_q == wb_rd_addr) idex_rs1_q <= wb_rd_data;
        if (idex_rs2_addr_q == wb_rd_addr) idex_rs2_q <= wb_rd_data;
      end
    end else if (trap_taken_mem || redirect_ex || bubble_ex) begin
      idex_valid_q       <= 1'b0;
      idex_ctrl_q        <= '0;
      idex_pc_q          <= 32'd0;
      idex_rs1_q         <= 32'd0;
      idex_rs2_q         <= 32'd0;
      idex_imm_q         <= 32'd0;
      idex_rs1_addr_q    <= 5'd0;
      idex_rs2_addr_q    <= 5'd0;
      idex_rd_addr_q     <= 5'd0;
      idex_pred_taken_q  <= 1'b0;
      idex_pred_target_q <= 32'd0;
    end else begin
      idex_valid_q       <= ifid_valid_q;
      idex_ctrl_q        <= ifid_valid_q ? id_ctrl : '0;
      idex_pc_q          <= ifid_pc_q;
      idex_rs1_q         <= id_rs1_data;
      idex_rs2_q         <= id_rs2_data;
      idex_imm_q         <= id_imm;
      idex_rs1_addr_q    <= id_rs1_addr;
      idex_rs2_addr_q    <= id_rs2_addr;
      idex_rd_addr_q     <= id_rd_addr;
      idex_pred_taken_q  <= ifid_pred_taken_q;
      idex_pred_target_q <= ifid_pred_target_q;
    end
  end

  // ================= EX =================
  logic [31:0] ex_alu_result, ex_store_data;
  logic [1:0]  fwd_a_sel, fwd_b_sel;
  logic [31:0] exmem_alu_result_q, exmem_pc4_q, exmem_fwd_data, memwb_wb_data_q;
  ctrl_t       exmem_ctrl_q;

  logic [31:0] jump_target_ex, branch_target_ex;
  logic        jump_taken_ex, branch_taken_ex;
  logic        ex_misaligned_exc, ex_inst_misaligned_exc;

  // Forward PC+4 for JAL/JALR, otherwise ALU result
  assign exmem_fwd_data = (exmem_ctrl_q.wb_sel == WB_PC4) ? exmem_pc4_q : exmem_alu_result_q;

  ex_stage ex_stage_inst (
      .ctrl               (idex_ctrl_q),
      .pc                 (idex_pc_q),
      .rs1_data           (idex_rs1_q),
      .rs2_data           (idex_rs2_q),
      .imm                (idex_imm_q),
      .fwd_a_sel          (fwd_a_sel),
      .fwd_b_sel          (fwd_b_sel),
      .fwd_exmem_data     (exmem_fwd_data),
      .fwd_memwb_data     (memwb_wb_data_q),
      .alu_result         (ex_alu_result),
      .store_data         (ex_store_data),
      .jump_target        (jump_target_ex),
      .jump_taken         (jump_taken_ex),
      .branch_target      (branch_target_ex),
      .branch_taken       (branch_taken_ex),
      .misaligned_exc     (ex_misaligned_exc),
      .inst_misaligned_exc(ex_inst_misaligned_exc)
  );

  // Synchronous exception detection up through EX
  logic        ex_exc_valid;
  logic [31:0] ex_exc_cause;

  assign ex_exc_valid = idex_valid_q && (
      idex_ctrl_q.illegal ||
      idex_ctrl_q.is_ecall ||
      ex_misaligned_exc ||
      ex_inst_misaligned_exc
  );

  always_comb begin
    if (idex_ctrl_q.illegal)         ex_exc_cause = 32'd2;  // Illegal instruction
    else if (idex_ctrl_q.is_ecall)   ex_exc_cause = 32'd11; // ECALL (M-mode)
    else if (ex_inst_misaligned_exc) ex_exc_cause = 32'd0;  // Instruction address misaligned
    else if (idex_ctrl_q.mem_write)  ex_exc_cause = 32'd6;  // Store address misaligned
    else                             ex_exc_cause = 32'd4;  // Load address misaligned
  end

  // Branch/jump resolution vs. IF prediction
  logic        actual_taken_ex;
  logic [31:0] actual_target_ex;
  logic        mispredict_ex;

  assign actual_taken_ex  = !ex_exc_valid && (jump_taken_ex || branch_taken_ex);
  assign actual_target_ex = jump_taken_ex ? jump_target_ex : branch_target_ex;

  assign mispredict_ex = idex_valid_q && !ex_exc_valid && (
      (actual_taken_ex != idex_pred_taken_q) ||
      (actual_taken_ex && (actual_target_ex != idex_pred_target_q))
  );

  assign redirect_ex        = mispredict_ex;
  assign redirect_target_ex = actual_taken_ex ? actual_target_ex : (idex_pc_q + 32'd4);

  // Train BTB+BHT once per resolved branch/JAL (gated by !mem_stall so stalls never double-train)
  logic bp_track_cond_ex;
  assign bp_track_cond_ex = idex_ctrl_q.is_branch;
  assign bp_update_en     = !mem_stall && idex_valid_q &&
                            (idex_ctrl_q.is_branch || (idex_ctrl_q.is_jump && idex_ctrl_q.opa_sel == OP_A_PC)) &&
                            !ex_exc_valid && !trap_taken_mem;
  assign bp_update_pc     = idex_pc_q;
  assign bp_update_taken  = branch_taken_ex || jump_taken_ex;
  assign bp_update_target = actual_target_ex;

  // ============== EX/MEM register ==============
  logic        exmem_valid_q;
  logic [31:0] exmem_store_data_q;
  logic [4:0]  exmem_rd_addr_q;
  logic [31:0] exmem_pc_q;
  logic        exmem_exc_valid_q;
  logic [31:0] exmem_exc_cause_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      exmem_valid_q      <= 1'b0;
      exmem_ctrl_q       <= '0;
      exmem_alu_result_q <= 32'd0;
      exmem_store_data_q <= 32'd0;
      exmem_pc4_q        <= 32'd0;
      exmem_rd_addr_q    <= 5'd0;
      exmem_pc_q         <= 32'd0;
      exmem_exc_valid_q  <= 1'b0;
      exmem_exc_cause_q  <= 32'd0;
    end else if (mem_stall) begin
      // Freeze EX/MEM across memory-hierarchy stalls
    end else if (trap_taken_mem) begin
      exmem_valid_q      <= 1'b0;
      exmem_ctrl_q       <= '0;
      exmem_alu_result_q <= 32'd0;
      exmem_store_data_q <= 32'd0;
      exmem_pc4_q        <= 32'd0;
      exmem_rd_addr_q    <= 5'd0;
      exmem_pc_q         <= 32'd0;
      exmem_exc_valid_q  <= 1'b0;
      exmem_exc_cause_q  <= 32'd0;
    end else begin
      exmem_valid_q      <= idex_valid_q;
      exmem_ctrl_q       <= idex_ctrl_q;
      exmem_alu_result_q <= ex_alu_result;
      exmem_store_data_q <= ex_store_data;
      exmem_pc4_q        <= idex_pc_q + 32'd4;
      exmem_rd_addr_q    <= idex_rd_addr_q;
      exmem_pc_q         <= idex_pc_q;
      exmem_exc_valid_q  <= ex_exc_valid;
      exmem_exc_cause_q  <= ex_exc_cause;
    end
  end

  // ================= MEM & Precise Exception Commit =================
  assign trap_taken_mem = exmem_valid_q && exmem_exc_valid_q;

  logic [31:0] epc_q, cause_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      epc_q   <= 32'd0;
      cause_q <= 32'd0;
    end else if (!mem_stall && trap_taken_mem) begin
      epc_q   <= exmem_pc_q;
      cause_q <= exmem_exc_cause_q;
    end
  end

  logic [31:0] mem_rdata;

  mem_stage mem_stage_inst (
      .clk       (clk),
      .rst_n     (rst_n),
      .valid     (exmem_valid_q && !trap_taken_mem),
      .ctrl      (exmem_ctrl_q),
      .alu_result(exmem_alu_result_q),
      .store_data(exmem_store_data_q),
      .ext_stall (icache_stall),
      .mem_rdata (mem_rdata),
      .dmem_stall(dcache_stall)
  );

  // ============== MEM/WB register ==============
  logic        memwb_valid_q;
  ctrl_t       memwb_ctrl_q;
  logic [31:0] memwb_alu_result_q, memwb_mem_rdata_q, memwb_pc4_q;
  logic [31:0] memwb_store_addr_q, memwb_store_data_q;
  logic [4:0]  memwb_rd_addr_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      memwb_valid_q       <= 1'b0;
      memwb_ctrl_q        <= '0;
      memwb_alu_result_q  <= 32'd0;
      memwb_mem_rdata_q   <= 32'd0;
      memwb_pc4_q         <= 32'd0;
      memwb_rd_addr_q     <= 5'd0;
      memwb_store_addr_q  <= 32'd0;
      memwb_store_data_q  <= 32'd0;
    end else if (mem_stall || trap_taken_mem) begin
      // Bubble MEM/WB during mem_stall (prevent double-retire) and squash trapping instruction
      memwb_valid_q       <= 1'b0;
      memwb_ctrl_q        <= '0;
      memwb_alu_result_q  <= 32'd0;
      memwb_mem_rdata_q   <= 32'd0;
      memwb_pc4_q         <= 32'd0;
      memwb_rd_addr_q     <= 5'd0;
      memwb_store_addr_q  <= 32'd0;
      memwb_store_data_q  <= 32'd0;
    end else begin
      memwb_valid_q       <= exmem_valid_q;
      memwb_ctrl_q        <= exmem_ctrl_q;
      memwb_alu_result_q  <= exmem_alu_result_q;
      memwb_mem_rdata_q   <= mem_rdata;
      memwb_pc4_q         <= exmem_pc4_q;
      memwb_rd_addr_q     <= exmem_rd_addr_q;
      memwb_store_addr_q  <= exmem_alu_result_q;
      memwb_store_data_q  <= exmem_store_data_q;
    end
  end

  // ================= WB =================
  wb_stage wb_stage_inst (
      .ctrl      (memwb_ctrl_q),
      .alu_result(memwb_alu_result_q),
      .mem_rdata (memwb_mem_rdata_q),
      .pc_plus4  (memwb_pc4_q),
      .wb_data   (memwb_wb_data_q)
  );

  assign wb_rd_addr = memwb_rd_addr_q;
  assign wb_rd_data = memwb_wb_data_q;
  assign wb_rd_we   = memwb_valid_q && memwb_ctrl_q.reg_write;

  // ================= Hazard Unit =================
  hazard_unit hazard_unit_inst (
      .id_rs1_addr    (id_rs1_addr),
      .id_rs2_addr    (id_rs2_addr),
      .idex_rs1_addr  (idex_rs1_addr_q),
      .idex_rs2_addr  (idex_rs2_addr_q),
      .idex_rd_addr   (idex_rd_addr_q),
      .idex_mem_read  (idex_valid_q && idex_ctrl_q.mem_read),
      .exmem_rd_addr  (exmem_rd_addr_q),
      .exmem_reg_write(exmem_valid_q && !trap_taken_mem && exmem_ctrl_q.reg_write),
      .memwb_rd_addr  (memwb_rd_addr_q),
      .memwb_reg_write(memwb_valid_q && memwb_ctrl_q.reg_write),
      .fwd_a_sel      (fwd_a_sel),
      .fwd_b_sel      (fwd_b_sel),
      .stall_if       (stall_if),
      .stall_id       (stall_id),
      .bubble_ex      (bubble_ex)
  );

  // ================= Phase 2 & Phase 3 Performance Counters =================
  logic        first_retire_q;
  logic [31:0] perf_cycles_q, perf_retired_q, perf_stall_flush_q;
  logic [31:0] perf_branches_q, perf_branch_mispredicts_q;
  logic [31:0] cycle_count_q, retire_count_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      first_retire_q            <= 1'b0;
      perf_cycles_q             <= 32'd0;
      perf_retired_q            <= 32'd0;
      perf_stall_flush_q        <= 32'd0;
      perf_branches_q           <= 32'd0;
      perf_branch_mispredicts_q <= 32'd0;
      cycle_count_q             <= 32'd0;
      retire_count_q            <= 32'd0;
    end else begin
      perf_cycles_q <= perf_cycles_q + 32'd1;
      cycle_count_q <= cycle_count_q + 32'd1;
      if (memwb_valid_q) begin
        first_retire_q <= 1'b1;
        perf_retired_q <= perf_retired_q + 32'd1;
        retire_count_q <= retire_count_q + 32'd1;
      end else if (first_retire_q) begin
        perf_stall_flush_q <= perf_stall_flush_q + 32'd1;
      end
      if (!mem_stall && idex_valid_q && bp_track_cond_ex && !ex_exc_valid && !trap_taken_mem) begin
        perf_branches_q <= perf_branches_q + 32'd1;
        if (mispredict_ex)
          perf_branch_mispredicts_q <= perf_branch_mispredicts_q + 32'd1;
      end
    end
  end

endmodule : core_top
