// ============================================================
// tb_core.sv — Verilator 5+ self-checking testbench harness.
//
// Loads a .hex program into instruction memory, dumps waveforms
// to dump.vcd, writes retirement traces to retire_log.txt, and
// halts cleanly when EBREAK retires (or after MAX_CYCLES).
//
// Log format (matches sw/golden_model.py):
//   <pc_hex> R <rd_dec> <wdata_hex>          (reg writes, rd != 0)
//   <pc_hex> M <addr_hex> <data_hex> <size>  (stores)
// ============================================================
`timescale 1ns/1ps

module tb_core;

  logic clk   = 1'b0;
  logic rst_n = 1'b0;

  core_top dut (
      .clk  (clk),
      .rst_n(rst_n)
  );

  always #5 clk <= ~clk;

  integer trace_fd;
  string  program_hex;
  int     max_cycles;
  int     cycle_count = 0;

  initial begin
    if (!$value$plusargs("PROGRAM=%s", program_hex))
      program_hex = "tb/programs/sample_hazards.hex";
    if (!$value$plusargs("MAX_CYCLES=%d", max_cycles))
      max_cycles = 1000;

    $dumpfile("dump.vcd");
    $dumpvars(0, tb_core);

    $readmemh(program_hex, dut.if_stage_inst.imem_inst.mem);

    trace_fd = $fopen("retire_log.txt", "w");
    if (trace_fd == 0) begin
      $fatal(1, "ERROR: could not open retire_log.txt for writing");
    end

    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;

    while (cycle_count < max_cycles) begin
      @(posedge clk);
      cycle_count++;
    end

    $fclose(trace_fd);
    $display("tb_core: reached MAX_CYCLES (%0d) on %s", max_cycles, program_hex);
    $finish;
  end

  logic [31:0] retire_pc;
  assign retire_pc = dut.memwb_pc4_q - 32'd4;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      // Held in reset: no trace logging
    end else if (dut.memwb_valid_q) begin
      if (dut.memwb_ctrl_q.is_ebreak) begin
        $fclose(trace_fd);
        $display("tb_core: EBREAK retired at PC=0x%08h after %0d cycles (%s)",
                 retire_pc, cycle_count, program_hex);
        $finish;
      end else if (dut.memwb_ctrl_q.reg_write && (dut.memwb_rd_addr_q != 5'd0)) begin
        $fdisplay(trace_fd, "%08h R %0d %08h",
                  retire_pc, dut.memwb_rd_addr_q, dut.memwb_wb_data_q);
      end else if (dut.memwb_ctrl_q.mem_write) begin
        $fdisplay(trace_fd, "%08h M %08h %08h %0d",
                  retire_pc, dut.memwb_store_addr_q, dut.memwb_store_data_q,
                  dut.memwb_ctrl_q.mem_size);
      end
    end
  end

`ifdef COVERAGE
  final begin
    int ast_fd;
    $c("VerilatedCov::write(\"cov_out/coverage.dat\");");
    ast_fd = $fopen("cov_out/assertion_stats.csv", "w");
    $fdisplay(ast_fd, "id,evals,trig,fails");
    $fdisplay(ast_fd, "A1,%0d,%0d,%0d", dut.ast_eval_p0_invalid_q, dut.ast_trig_p0_invalid_q, dut.ast_fail_p0_invalid_q);
    $fdisplay(ast_fd, "A2,%0d,%0d,%0d", dut.ast_eval_p0_x0_q,      dut.ast_trig_p0_x0_q,      dut.ast_fail_p0_x0_q);
    $fdisplay(ast_fd, "A3,%0d,%0d,%0d", dut.ast_eval_p0_alu_op_q,  dut.ast_trig_p0_alu_op_q,  dut.ast_fail_p0_alu_op_q);
    $fdisplay(ast_fd, "B1,%0d,%0d,%0d", dut.ast_eval_p1_fwd_pri_q, dut.ast_trig_p1_fwd_pri_q, dut.ast_fail_p1_fwd_pri_q);
    $fdisplay(ast_fd, "B2,%0d,%0d,%0d", dut.ast_eval_p1_fwd_x0_q,  dut.ast_trig_p1_fwd_x0_q,  dut.ast_fail_p1_fwd_x0_q);
    $fdisplay(ast_fd, "B3,%0d,%0d,%0d", dut.ast_eval_p1_loaduse_q, dut.ast_trig_p1_loaduse_q, dut.ast_fail_p1_loaduse_q);
    $fdisplay(ast_fd, "C1,%0d,%0d,%0d", dut.ast_eval_p2_flush_q,   dut.ast_trig_p2_flush_q,   dut.ast_fail_p2_flush_q);
    $fdisplay(ast_fd, "C2,%0d,%0d,%0d", dut.ast_eval_p2_signed_q,  dut.ast_trig_p2_signed_q,  dut.ast_fail_p2_signed_q);
    $fdisplay(ast_fd, "C3,%0d,%0d,%0d", dut.ast_eval_p2_unsign_q,  dut.ast_trig_p2_unsign_q,  dut.ast_fail_p2_unsign_q);
    $fdisplay(ast_fd, "C4,%0d,%0d,%0d", dut.ast_eval_p2_bht_sat_q, dut.ast_trig_p2_bht_sat_q, dut.ast_fail_p2_bht_sat_q);
    $fdisplay(ast_fd, "C5,%0d,%0d,%0d", dut.ast_eval_p2_bp_upd_q,  dut.ast_trig_p2_bp_upd_q,  dut.ast_fail_p2_bp_upd_q);
    $fdisplay(ast_fd, "C6,%0d,%0d,%0d", dut.ast_eval_p2_squash_q,  dut.ast_trig_p2_squash_q,  dut.ast_fail_p2_squash_q);
    $fdisplay(ast_fd, "D1,%0d,%0d,%0d",
              dut.if_stage_inst.icache_inst.ast_eval_cache_hit_q + dut.mem_stage_inst.dcache_inst.ast_eval_cache_hit_q,
              dut.if_stage_inst.icache_inst.ast_trig_cache_hit_q + dut.mem_stage_inst.dcache_inst.ast_trig_cache_hit_q,
              dut.if_stage_inst.icache_inst.ast_fail_cache_hit_q + dut.mem_stage_inst.dcache_inst.ast_fail_cache_hit_q);
    $fdisplay(ast_fd, "D2,%0d,%0d,%0d",
              dut.if_stage_inst.icache_inst.ast_eval_cache_miss_q + dut.mem_stage_inst.dcache_inst.ast_eval_cache_miss_q,
              dut.if_stage_inst.icache_inst.ast_trig_cache_miss_q + dut.mem_stage_inst.dcache_inst.ast_trig_cache_miss_q,
              dut.if_stage_inst.icache_inst.ast_fail_cache_miss_q + dut.mem_stage_inst.dcache_inst.ast_fail_cache_miss_q);
    $fdisplay(ast_fd, "D3,%0d,%0d,%0d",
              dut.if_stage_inst.icache_inst.ast_eval_cache_lru_q + dut.mem_stage_inst.dcache_inst.ast_eval_cache_lru_q,
              dut.if_stage_inst.icache_inst.ast_trig_cache_lru_q + dut.mem_stage_inst.dcache_inst.ast_trig_cache_lru_q,
              dut.if_stage_inst.icache_inst.ast_fail_cache_lru_q + dut.mem_stage_inst.dcache_inst.ast_fail_cache_lru_q);
    $fdisplay(ast_fd, "D4,%0d,%0d,%0d",
              dut.if_stage_inst.itlb_inst.ast_eval_tlb_hit_q + dut.mem_stage_inst.dtlb_inst.ast_eval_tlb_hit_q,
              dut.if_stage_inst.itlb_inst.ast_trig_tlb_hit_q + dut.mem_stage_inst.dtlb_inst.ast_trig_tlb_hit_q,
              dut.if_stage_inst.itlb_inst.ast_fail_tlb_hit_q + dut.mem_stage_inst.dtlb_inst.ast_fail_tlb_hit_q);
    $fclose(ast_fd);
  end
`endif

endmodule : tb_core
