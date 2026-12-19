// ============================================================
// mem_stage.sv — Data Memory Stage with TLB + Set-Associative Cache.
// Phase 3: Places an 8-entry dTLB + single-level PTW and a
// 2-way set-associative write-back D-cache in front of dmem.
// ============================================================
module mem_stage import rv32i_pkg::*; #(
    parameter int MEM_LATENCY = 2
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        valid,
    input  ctrl_t       ctrl,
    input  logic [31:0] alu_result,   // Virtual byte address
    input  logic [31:0] store_data,
    input  logic        ext_stall,    // External stall (icache_stall)
    output logic [31:0] mem_rdata,
    output logic        dmem_stall
);

  localparam int PAGE_BITS = 10; // 1 KB pages (16 pages in 16 KB dmem)
  localparam int VPN_W     = 32 - PAGE_BITS;
  localparam int LAT_W     = (MEM_LATENCY > 1) ? $clog2(MEM_LATENCY) : 1;

  logic mem_op;
  assign mem_op = rst_n && valid && (ctrl.mem_read || ctrl.mem_write);

  // Hold registers so a completed MEM operation isn't re-issued during icache_stall
  logic        mem_done_q, dtlb_done_q;
  logic [31:0] mem_paddr_q, mem_rdata_q;

  // Data TLB + single-level Page Table Walker
  logic             dtlb_lookup_valid, dtlb_hit;
  logic [31:0]      dtlb_paddr;
  logic             ptw_refill_en;
  logic [VPN_W-1:0] ptw_refill_vpn, ptw_refill_ppn;

  assign dtlb_lookup_valid = mem_op && !mem_done_q && !dtlb_done_q;

  tlb #(
      .ENTRIES  (8),
      .PAGE_BITS(PAGE_BITS)
  ) dtlb_inst (
      .clk         (clk),
      .rst_n       (rst_n),
      .lookup_valid(dtlb_lookup_valid),
      .vaddr       (alu_result),
      .tlb_hit     (dtlb_hit),
      .paddr       (dtlb_paddr),
      .refill_en   (ptw_refill_en),
      .refill_vpn  (ptw_refill_vpn),
      .refill_ppn  (ptw_refill_ppn)
  );

  page_table_walker #(
      .PAGE_BITS  (PAGE_BITS),
      .PT_ENTRIES (64),
      .PTW_LATENCY(3)
  ) dtlb_ptw_inst (
      .clk       (clk),
      .rst_n     (rst_n),
      .miss_valid(dtlb_lookup_valid && !dtlb_hit),
      .miss_vaddr(alu_result),
      .refill_en (ptw_refill_en),
      .refill_vpn(ptw_refill_vpn),
      .refill_ppn(ptw_refill_ppn)
  );

  // Data Cache (16 sets x 16 B x 2-way = 512 B, write-back)
  logic        dcache_req_valid;
  logic [31:0] dcache_req_addr, dcache_resp_rdata;
  logic        dcache_resp_ready;
  logic        dcache_mem_req_valid, dcache_mem_req_we;
  logic [31:0] dcache_mem_req_addr, dcache_mem_req_wdata;
  logic [31:0] dmem_rdata;
  logic        dmem_resp_ready;
  logic [LAT_W-1:0] lat_cnt_q;

  assign dcache_req_valid = mem_op && !mem_done_q && (dtlb_done_q || dtlb_hit);
  assign dcache_req_addr  = dtlb_done_q ? mem_paddr_q : dtlb_paddr;

  cache #(
      .NUM_SETS  (16),
      .BLOCK_SIZE(16),
      .ASSOC     (2)
  ) dcache_inst (
      .clk           (clk),
      .rst_n         (rst_n),
      .req_valid     (dcache_req_valid),
      .req_we        (ctrl.mem_write),
      .req_addr      (dcache_req_addr),
      .req_wdata     (store_data),
      .req_size      (ctrl.mem_size),
      .resp_rdata    (dcache_resp_rdata),
      .resp_ready    (dcache_resp_ready),
      .mem_req_valid (dcache_mem_req_valid),
      .mem_req_we    (dcache_mem_req_we),
      .mem_req_addr  (dcache_mem_req_addr),
      .mem_req_wdata (dcache_mem_req_wdata),
      .mem_resp_rdata(dmem_rdata),
      .mem_resp_ready(dmem_resp_ready)
  );

  // Backing data memory (32-bit word transfers for cache refill/writeback)
  assign dmem_resp_ready = dcache_mem_req_valid &&
                           ((MEM_LATENCY <= 1) || (lat_cnt_q == LAT_W'(MEM_LATENCY - 1)));

  dmem #(.BYTES(16384)) dmem_inst (
      .clk        (clk),
      .addr       (dcache_mem_req_addr),
      .wdata      (dcache_mem_req_wdata),
      .we         (dcache_mem_req_valid && dcache_mem_req_we && dmem_resp_ready),
      .size       (2'b10),
      .is_unsigned(1'b0),
      .rdata      (dmem_rdata)
  );

  // Sign / zero extension for sub-word loads
  logic [31:0] ext_rdata;
  always_comb begin
    unique case (ctrl.mem_size)
      2'b00:   ext_rdata = ctrl.mem_unsigned ? {24'd0, dcache_resp_rdata[7:0]}
                                             : {{24{dcache_resp_rdata[7]}}, dcache_resp_rdata[7:0]};
      2'b01:   ext_rdata = ctrl.mem_unsigned ? {16'd0, dcache_resp_rdata[15:0]}
                                             : {{16{dcache_resp_rdata[15]}}, dcache_resp_rdata[15:0]};
      default: ext_rdata = dcache_resp_rdata;
    endcase
  end

  assign dmem_stall = mem_op && !mem_done_q &&
                      ((!dtlb_done_q && !dtlb_hit) || !dcache_resp_ready);
  assign mem_rdata  = mem_done_q ? mem_rdata_q : ext_rdata;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mem_done_q  <= 1'b0;
      dtlb_done_q <= 1'b0;
      mem_paddr_q <= 32'd0;
      mem_rdata_q <= 32'd0;
      lat_cnt_q   <= '0;
    end else begin
      // Backing memory latency counter
      if (!dcache_mem_req_valid || dmem_resp_ready) begin
        lat_cnt_q <= '0;
      end else begin
        lat_cnt_q <= lat_cnt_q + LAT_W'(1);
      end

      // Hold TLB translation across multi-cycle D-cache miss
      if (mem_op && !mem_done_q && !dtlb_done_q && dtlb_hit && !dcache_resp_ready) begin
        dtlb_done_q <= 1'b1;
        mem_paddr_q <= dtlb_paddr;
      end else if (!dmem_stall && !ext_stall) begin
        dtlb_done_q <= 1'b0;
      end

      // Hold completed MEM result if icache_stall keeps EX/MEM frozen
      if (mem_op && !mem_done_q && (dtlb_done_q || dtlb_hit) && dcache_resp_ready && ext_stall) begin
        mem_done_q  <= 1'b1;
        mem_rdata_q <= ext_rdata;
        dtlb_done_q <= 1'b0;
      end else if (!dmem_stall && !ext_stall) begin
        mem_done_q <= 1'b0;
      end
    end
  end

endmodule : mem_stage
