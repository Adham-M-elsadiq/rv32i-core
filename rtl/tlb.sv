// ============================================================
// tlb.sv — Fully-Associative TLB + Single-Level Page Table Walker
// ------------------------------------------------------------
// Phase 3 implementation:
//   - tlb: Configurable ENTRIES (4-8) fully-associative TLB with
//     true LRU replacement, valid/permission bits, and hit/miss counters.
//   - page_table_walker: Single-level page table walk on TLB miss
//     with configurable PTW_LATENCY cycles and identity-mapped
//     default PTE initialization (VPN -> PPN).
// ============================================================
module tlb #(
    parameter int ENTRIES   = 8,
    parameter int PAGE_BITS = 12  // Default 4 KB pages
) (
    input  logic        clk,
    input  logic        rst_n,

    // Translation lookup
    input  logic        lookup_valid,
    input  logic [31:0] vaddr,
    output logic        tlb_hit,
    output logic [31:0] paddr,

    // Refill interface (from hardware page walker or software fill)
    input  logic                  refill_en,
    input  logic [31-PAGE_BITS:0] refill_vpn,
    input  logic [31-PAGE_BITS:0] refill_ppn
);

  localparam int VPN_W = 32 - PAGE_BITS;
  localparam int IDX_W = (ENTRIES > 1) ? $clog2(ENTRIES) : 1;

  logic             valid_q    [0:ENTRIES-1];
  logic             perm_rwx_q [0:ENTRIES-1]; // Valid R/W/X permission bit
  logic [VPN_W-1:0] vpn_q      [0:ENTRIES-1];
  logic [VPN_W-1:0] ppn_q      [0:ENTRIES-1];
  logic [IDX_W-1:0] age_q      [0:ENTRIES-1]; // 0 = MRU, ENTRIES-1 = LRU

  // Performance counters (count 1 miss per miss event, not per stall cycle)
  logic [31:0] hit_count_q;
  logic [31:0] miss_count_q;
  logic        miss_counted_q;

  logic [VPN_W-1:0]     req_vpn;
  logic [PAGE_BITS-1:0] req_page_off;
  logic [ENTRIES-1:0]   match_vec;
  logic [IDX_W-1:0]     hit_idx;
  logic [IDX_W-1:0]     victim_idx;
  logic [IDX_W-1:0]     max_age;
  logic                 found_invalid;
  logic                 refill_already_present;
  logic [IDX_W-1:0]     refill_target_idx;

  assign req_vpn      = vaddr[31:PAGE_BITS];
  assign req_page_off = vaddr[PAGE_BITS-1:0];

  // Associative lookup & victim selection
  always_comb begin
    match_vec = '0;
    hit_idx   = '0;
    for (int i = 0; i < ENTRIES; i++) begin
      if (valid_q[i] && perm_rwx_q[i] && (vpn_q[i] == req_vpn)) begin
        match_vec[i] = 1'b1;
        hit_idx      = IDX_W'(i);
      end
    end

    tlb_hit = lookup_valid && (|match_vec);
    paddr   = tlb_hit ? {ppn_q[hit_idx], req_page_off} : vaddr;

    // Victim: prefer invalid entry, otherwise entry with maximum LRU age
    victim_idx    = '0;
    max_age       = '0;
    found_invalid = 1'b0;
    for (int i = 0; i < ENTRIES; i++) begin
      if (!valid_q[i] && !found_invalid) begin
        victim_idx    = IDX_W'(i);
        found_invalid = 1'b1;
      end else if (!found_invalid && (age_q[i] >= max_age)) begin
        max_age    = age_q[i];
        victim_idx = IDX_W'(i);
      end
    end

    refill_already_present = 1'b0;
    refill_target_idx      = victim_idx;
    for (int i = 0; i < ENTRIES; i++) begin
      if (valid_q[i] && (vpn_q[i] == refill_vpn)) begin
        refill_already_present = 1'b1;
        refill_target_idx      = IDX_W'(i);
      end
    end
  end

  // Sequential LRU, refill, and counter updates
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      hit_count_q    <= 32'd0;
      miss_count_q   <= 32'd0;
      miss_counted_q <= 1'b0;
      for (int i = 0; i < ENTRIES; i++) begin
        valid_q[i]    <= 1'b0;
        perm_rwx_q[i] <= 1'b0;
        vpn_q[i]      <= '0;
        ppn_q[i]      <= '0;
        age_q[i]      <= IDX_W'(i);
      end
    end else begin
      if (refill_en) begin
        valid_q[refill_target_idx]    <= 1'b1;
        perm_rwx_q[refill_target_idx] <= 1'b1;
        vpn_q[refill_target_idx]      <= refill_vpn;
        ppn_q[refill_target_idx]      <= refill_ppn;

        // Promote refill_target_idx to MRU (age 0)
        for (int i = 0; i < ENTRIES; i++) begin
          if (IDX_W'(i) == refill_target_idx) begin
            age_q[i] <= '0;
          end else if (refill_already_present) begin
            if (age_q[i] < age_q[refill_target_idx]) begin
              age_q[i] <= age_q[i] + IDX_W'(1);
            end
          end else if (age_q[i] < IDX_W'(ENTRIES - 1)) begin
            age_q[i] <= age_q[i] + IDX_W'(1);
          end
        end
      end else if (lookup_valid) begin
        if (tlb_hit) begin
          if (!miss_counted_q) begin
            hit_count_q <= hit_count_q + 32'd1;
          end
          miss_counted_q <= 1'b0;
          for (int i = 0; i < ENTRIES; i++) begin
            if (IDX_W'(i) == hit_idx) begin
              age_q[i] <= '0;
            end else if (age_q[i] < age_q[hit_idx]) begin
              age_q[i] <= age_q[i] + IDX_W'(1);
            end
          end
        end else if (!miss_counted_q) begin
          miss_count_q   <= miss_count_q + 32'd1;
          miss_counted_q <= 1'b1;
        end
      end else begin
        miss_counted_q <= 1'b0;
      end
    end
  end

  // ================= Bonus: TLB Assertions & Coverage =================
  int unsigned ast_eval_tlb_hit_q, ast_trig_tlb_hit_q, ast_fail_tlb_hit_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ast_eval_tlb_hit_q <= 0; ast_trig_tlb_hit_q <= 0; ast_fail_tlb_hit_q <= 0;
    end else begin
      // A TLB hit must return the correct physical address translation
      ast_eval_tlb_hit_q <= ast_eval_tlb_hit_q + 1;
      if (tlb_hit) begin
        ast_trig_tlb_hit_q <= ast_trig_tlb_hit_q + 1;
        if (paddr != {ppn_q[hit_idx], req_page_off})
          ast_fail_tlb_hit_q <= ast_fail_tlb_hit_q + 1;
      end
      assert (!(tlb_hit && (paddr != {ppn_q[hit_idx], req_page_off})))
        else $error("TLB hit returned incorrect physical address translation");

      // Functional coverage for TLB hit and TLB miss
      cover (lookup_valid && tlb_hit);
      cover (lookup_valid && !tlb_hit);
    end
  end

endmodule : tlb




// ============================================================
// page_table_walker — Single-Level Hardware Page Table Walker
// ------------------------------------------------------------
// On a TLB miss (lookup_valid && !tlb_hit), walks a single-level
// page table for PTW_LATENCY cycles and pulses refill_en for 1 cycle.
// ============================================================
module page_table_walker #(
    parameter int PAGE_BITS   = 10, // 1 KB pages -> 16 pages in 16 KB
    parameter int PT_ENTRIES  = 64,
    parameter int PTW_LATENCY = 3
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  miss_valid,
    input  logic [31:0]           miss_vaddr,
    output logic                  refill_en,
    output logic [31-PAGE_BITS:0] refill_vpn,
    output logic [31-PAGE_BITS:0] refill_ppn
);

  localparam int VPN_W   = 32 - PAGE_BITS;
  localparam int PT_IDX_W = $clog2(PT_ENTRIES);
  localparam int CNT_W   = (PTW_LATENCY > 1) ? $clog2(PTW_LATENCY + 1) : 2;

  typedef enum logic [1:0] {
    PTW_IDLE,
    PTW_WALK,
    PTW_REFILL
  } ptw_state_e;

  ptw_state_e state_q;

  // Single-level page table entries: {valid, ppn}
  logic             pte_valid [0:PT_ENTRIES-1];
  logic [VPN_W-1:0] pte_ppn   [0:PT_ENTRIES-1];

  logic [VPN_W-1:0] walk_vpn_q;
  logic [CNT_W-1:0] walk_cnt_q;

  assign refill_en  = (state_q == PTW_REFILL);
  assign refill_vpn = walk_vpn_q;
  assign refill_ppn = pte_valid[walk_vpn_q[PT_IDX_W-1:0]]
                    ? pte_ppn[walk_vpn_q[PT_IDX_W-1:0]]
                    : walk_vpn_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q    <= PTW_IDLE;
      walk_vpn_q <= '0;
      walk_cnt_q <= '0;
      for (int i = 0; i < PT_ENTRIES; i++) begin
        pte_valid[i] <= 1'b1;
        pte_ppn[i]   <= VPN_W'(i);
      end
    end else begin
      unique case (state_q)
        PTW_IDLE: begin
          if (miss_valid) begin
            walk_vpn_q <= miss_vaddr[31:PAGE_BITS];
            walk_cnt_q <= CNT_W'(PTW_LATENCY - 1);
            state_q    <= (PTW_LATENCY <= 1) ? PTW_REFILL : PTW_WALK;
          end
        end

        PTW_WALK: begin
          if (walk_cnt_q == '0) begin
            state_q <= PTW_REFILL;
          end else begin
            walk_cnt_q <= walk_cnt_q - CNT_W'(1);
          end
        end

        PTW_REFILL: begin
          state_q <= PTW_IDLE;
        end

        default: begin
          state_q <= PTW_IDLE;
        end
      endcase
    end
  end

endmodule : page_table_walker
