// ============================================================
// if_stage.sv — Program counter + Instruction TLB + Instruction Cache.
// Phase 3: Places an 8-entry iTLB + single-level PTW and a
// 2-way set-associative I-cache in front of imem_inst.
// ============================================================
module if_stage #(
    parameter int MEM_LATENCY = 2
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,          // Hold PC (mem_stall || stall_if)
    input  logic        ext_stall,      // External stall (dcache_stall || stall_if)
    input  logic        pc_sel_jump,    // 1 = redirect PC (gated by !mem_stall)
    input  logic [31:0] pc_jump_target,
    output logic [31:0] pc_out,
    output logic [31:0] instr_out,
    output logic        imem_stall
);

  localparam int PAGE_BITS = 10; // 1 KB pages (16 pages in 16 KB imem)
  localparam int VPN_W     = 32 - PAGE_BITS;
  localparam int LAT_W     = (MEM_LATENCY > 1) ? $clog2(MEM_LATENCY) : 1;

  logic [31:0] pc_q;

  // Handshake hold registers so a completed fetch is not re-counted during ext_stall
  logic        if_done_q, itlb_done_q;
  logic [31:0] if_paddr_q, if_instr_q;

  // Instruction TLB + single-level Page Table Walker
  logic             itlb_lookup_valid, itlb_hit;
  logic [31:0]      itlb_paddr;
  logic             ptw_refill_en;
  logic [VPN_W-1:0] ptw_refill_vpn, ptw_refill_ppn;

  assign itlb_lookup_valid = rst_n && !if_done_q && !itlb_done_q;

  tlb #(
      .ENTRIES  (8),
      .PAGE_BITS(PAGE_BITS)
  ) itlb_inst (
      .clk         (clk),
      .rst_n       (rst_n),
      .lookup_valid(itlb_lookup_valid),
      .vaddr       (pc_q),
      .tlb_hit     (itlb_hit),
      .paddr       (itlb_paddr),
      .refill_en   (ptw_refill_en),
      .refill_vpn  (ptw_refill_vpn),
      .refill_ppn  (ptw_refill_ppn)
  );

  page_table_walker #(
      .PAGE_BITS  (PAGE_BITS),
      .PT_ENTRIES (64),
      .PTW_LATENCY(3)
  ) itlb_ptw_inst (
      .clk       (clk),
      .rst_n     (rst_n),
      .miss_valid(itlb_lookup_valid && !itlb_hit),
      .miss_vaddr(pc_q),
      .refill_en (ptw_refill_en),
      .refill_vpn(ptw_refill_vpn),
      .refill_ppn(ptw_refill_ppn)
  );

  // Instruction Cache (16 sets x 16 B x 2-way = 512 B)
  logic        icache_req_valid;
  logic [31:0] icache_req_addr, icache_resp_rdata;
  logic        icache_resp_ready;
  logic        icache_mem_req_valid, icache_mem_req_we;
  logic [31:0] icache_mem_req_addr, icache_mem_req_wdata;
  logic [31:0] imem_rdata;
  logic        imem_resp_ready;
  logic [LAT_W-1:0] lat_cnt_q;

  assign icache_req_valid = rst_n && !if_done_q && (itlb_done_q || itlb_hit);
  assign icache_req_addr  = itlb_done_q ? if_paddr_q : itlb_paddr;

  cache #(
      .NUM_SETS  (16),
      .BLOCK_SIZE(16),
      .ASSOC     (2)
  ) icache_inst (
      .clk           (clk),
      .rst_n         (rst_n),
      .req_valid     (icache_req_valid),
      .req_we        (1'b0),
      .req_addr      (icache_req_addr),
      .req_wdata     (32'd0),
      .req_size      (2'b10),
      .resp_rdata    (icache_resp_rdata),
      .resp_ready    (icache_resp_ready),
      .mem_req_valid (icache_mem_req_valid),
      .mem_req_we    (icache_mem_req_we),
      .mem_req_addr  (icache_mem_req_addr),
      .mem_req_wdata (icache_mem_req_wdata),
      .mem_resp_rdata(imem_rdata),
      .mem_resp_ready(imem_resp_ready)
  );

  // Backing instruction memory (path dut.if_stage_inst.imem_inst.mem preserved for tb_core)
  imem #(.DEPTH(4096)) imem_inst (
      .addr (icache_mem_req_addr),
      .rdata(imem_rdata)
  );

  assign imem_resp_ready = icache_mem_req_valid &&
                           ((MEM_LATENCY <= 1) || (lat_cnt_q == LAT_W'(MEM_LATENCY - 1)));

  assign imem_stall = rst_n && !if_done_q &&
                      ((!itlb_done_q && !itlb_hit) || !icache_resp_ready);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pc_q        <= 32'd0;
      if_done_q   <= 1'b0;
      itlb_done_q <= 1'b0;
      if_paddr_q  <= 32'd0;
      if_instr_q  <= 32'h0000_0013;
      lat_cnt_q   <= '0;
    end else begin
      // Backing memory latency counter
      if (!icache_mem_req_valid || imem_resp_ready) begin
        lat_cnt_q <= '0;
      end else begin
        lat_cnt_q <= lat_cnt_q + LAT_W'(1);
      end

      // Hold TLB translation across multi-cycle I-cache refill
      if (!if_done_q && !itlb_done_q && itlb_hit && !icache_resp_ready) begin
        itlb_done_q <= 1'b1;
        if_paddr_q  <= itlb_paddr;
      end else if (!stall) begin
        itlb_done_q <= 1'b0;
      end

      // Hold fetched instruction if external stall (dcache/load-use) keeps IF frozen
      if (!if_done_q && (itlb_done_q || itlb_hit) && icache_resp_ready && ext_stall) begin
        if_done_q   <= 1'b1;
        if_instr_q  <= icache_resp_rdata;
        itlb_done_q <= 1'b0;
      end else if (!stall) begin
        if_done_q <= 1'b0;
      end

      // PC update
      if (!stall) begin
        if (pc_sel_jump) pc_q <= pc_jump_target;
        else             pc_q <= pc_q + 32'd4;
      end
    end
  end

  assign pc_out    = pc_q;
  assign instr_out = if_done_q ? if_instr_q : icache_resp_rdata;

endmodule : if_stage
