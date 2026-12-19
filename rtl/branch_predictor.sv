// ============================================================
// branch_predictor.sv — PHASE 2: 2-Bit Saturating BHT + Tagged BTB
// ------------------------------------------------------------
// Implements a direct-mapped Branch Target Buffer (BTB) paired
// with a 2-bit saturating-counter Branch History Table (BHT):
//   - Combinational IF lookup using PC[7:2] index & PC[31:8] tag
//   - 2-bit saturating counters (00 Strong NT, 01 Weak NT,
//     10 Weak T, 11 Strong T) requiring 2 consecutive misses to
//     flip direction
//   - Synchronous EX update with tag allocation/replacement on miss
// ============================================================
module branch_predictor #(
    parameter int ENTRIES = 64
) (
    input  logic        clk,
    input  logic        rst_n,

    // Fetch-stage prediction query
    input  logic [31:0] fetch_pc,
    output logic        pred_taken,
    output logic [31:0] pred_target,

    // Execute-stage resolution update
    input  logic        update_en,
    input  logic [31:0] update_pc,
    input  logic        update_taken,
    input  logic [31:0] update_target
);

  // ----------------------------------------------------------
  // Step 1: Index and Tag Geometry
  //   RV32I instructions are 4-byte aligned (PC[1:0] == 2'b00),
  //   so we skip the lowest 2 bits and split PC[31:2] into:
  //     - Index: k = $clog2(ENTRIES) bits (PC[7:2] for 64 rows)
  //     - Tag  : remaining upper bits (PC[31:8], 24 bits)
  // ----------------------------------------------------------
  localparam int IDX_BITS = $clog2(ENTRIES);
  localparam int TAG_BITS = 32 - IDX_BITS - 2;

  logic [IDX_BITS-1:0] fetch_idx, update_idx;
  logic [TAG_BITS-1:0] fetch_tag, update_tag;

  assign fetch_idx  = fetch_pc[IDX_BITS+1:2];
  assign fetch_tag  = fetch_pc[31:IDX_BITS+2];
  assign update_idx = update_pc[IDX_BITS+1:2];
  assign update_tag = update_pc[31:IDX_BITS+2];

  // ----------------------------------------------------------
  // Step 2: BTB + BHT Storage Arrays
  //   Each row holds:
  //     - valid_q  : prevents false tag matches at PC=0 after reset
  //     - tag_q    : upper PC bits to prevent inter-branch aliasing
  //     - bht_q    : 2-bit saturating counter (MSB=1 -> Taken)
  //     - target_q : full 32-bit target address for 0-cycle IF jump
  // ----------------------------------------------------------
  logic                valid_q  [0:ENTRIES-1];
  logic [TAG_BITS-1:0] tag_q    [0:ENTRIES-1];
  logic [1:0]          bht_q    [0:ENTRIES-1];
  logic [31:0]         target_q [0:ENTRIES-1];

  // ----------------------------------------------------------
  // Step 3: Fetch Lookup (0-Cycle Redirect) & Next-State Logic
  //   - Predict Taken when the BTB entry is valid, fetch_pc is
  //     4-byte aligned, the tag matches, and BHT MSB == 1
  //     (2'b10 Weakly Taken or 2'b11 Strongly Taken).
  //   - Pre-compute update_bht_next for the EX update: saturate
  //     +1/-1 on BTB hit, or initialize to 2'b10 (T) / 2'b01 (NT)
  //     on BTB miss.
  // ----------------------------------------------------------
  logic       btb_hit;
  logic [1:0] fetch_bht_state;
  logic [1:0] update_bht_cur, update_bht_next;

  always_comb begin
    btb_hit         = valid_q[fetch_idx] &&
                      (fetch_pc[1:0] == 2'b00) &&
                      (tag_q[fetch_idx] == fetch_tag);
    fetch_bht_state = bht_q[fetch_idx];
    pred_taken      = btb_hit && fetch_bht_state[1];
    pred_target     = pred_taken ? target_q[fetch_idx] : (fetch_pc + 32'd4);

    update_bht_cur = bht_q[update_idx];
    if (valid_q[update_idx] && (tag_q[update_idx] == update_tag)) begin
      if (update_taken) begin
        update_bht_next = (update_bht_cur == 2'b11) ? 2'b11 : (update_bht_cur + 2'b01);
      end else begin
        update_bht_next = (update_bht_cur == 2'b00) ? 2'b00 : (update_bht_cur - 2'b01);
      end
    end else begin
      update_bht_next = update_taken ? 2'b10 : 2'b01;
    end
  end

  // ----------------------------------------------------------
  // Step 4: Synchronous Execute-Stage Update & Reset
  //   - Reset clears BTB valid bits and sets every 2-bit counter
  //     to 2'b01 (Weakly Not Taken).
  //   - When update_en fires from EX, allocates/updates the tag,
  //     target PC, and 2-bit counter at update_idx.
  // ----------------------------------------------------------
  /* verilator lint_off UNUSEDSIGNAL */
  logic [1:0] update_pc_align_unused;
  assign update_pc_align_unused = update_pc[1:0];
  /* verilator lint_on UNUSEDSIGNAL */

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < ENTRIES; i++) begin
        valid_q[i]  <= 1'b0;
        tag_q[i]    <= '0;
        bht_q[i]    <= 2'b01; // Weakly Not Taken
        target_q[i] <= 32'd0;
      end
    end else if (update_en) begin
      // Write BTB entry on miss or refresh target + counter on hit
      valid_q[update_idx]  <= 1'b1;
      tag_q[update_idx]    <= update_tag;
      target_q[update_idx] <= update_target;
      bht_q[update_idx]    <= update_bht_next;
    end
  end

endmodule : branch_predictor
