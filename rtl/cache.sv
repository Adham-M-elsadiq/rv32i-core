// ============================================================
// cache.sv — Configurable Direct-Mapped or 2-Way Set-Associative Cache
// ------------------------------------------------------------
// Phase 3 implementation:
//   - Configurable NUM_SETS, BLOCK_SIZE (bytes), ASSOC (1 or 2)
//   - Write-back, write-allocate policy with per-line dirty bit
//   - True LRU replacement for ASSOC=2 (direct-mapped for ASSOC=1)
//   - 0-cycle combinational hit; multi-cycle writeback + line refill on miss
//   - Sub-word (byte/half/word) read extraction and write merging
//   - Performance counters: hit_count_q, miss_count_q
// ============================================================
module cache #(
    parameter int NUM_SETS   = 16,
    parameter int BLOCK_SIZE = 16, // bytes per cache line (must be power of 2, >= 4)
    parameter int ASSOC      = 2   // 1 = direct-mapped, 2 = 2-way set-associative
) (
    input  logic        clk,
    input  logic        rst_n,

    // CPU-side request interface
    input  logic        req_valid,
    input  logic        req_we,
    input  logic [31:0] req_addr,
    input  logic [31:0] req_wdata,
    input  logic [1:0]  req_size,
    output logic [31:0] resp_rdata,
    output logic        resp_ready,

    // Backing-memory interface (32-bit word-addressed)
    output logic        mem_req_valid,
    output logic        mem_req_we,
    output logic [31:0] mem_req_addr,
    output logic [31:0] mem_req_wdata,
    input  logic [31:0] mem_resp_rdata,
    input  logic        mem_resp_ready
);

  localparam int WORDS_PER_LINE = BLOCK_SIZE / 4;
  localparam int OFFSET_BITS    = $clog2(BLOCK_SIZE);
  localparam int WORD_IDX_BITS  = $clog2(WORDS_PER_LINE);
  localparam int SET_BITS       = (NUM_SETS > 1) ? $clog2(NUM_SETS) : 1;
  localparam int TAG_BITS       = 32 - OFFSET_BITS - ((NUM_SETS > 1) ? $clog2(NUM_SETS) : 0);
  localparam int WAY_BITS       = (ASSOC > 1) ? $clog2(ASSOC) : 1;

  typedef enum logic [1:0] {
    S_IDLE,
    S_WRITEBACK,
    S_REFILL,
    S_RESPOND
  } state_e;

  state_e state_q;

  // Cache metadata and data arrays
  logic                    valid_mem [0:NUM_SETS-1][0:ASSOC-1];
  logic                    dirty_mem [0:NUM_SETS-1][0:ASSOC-1];
  logic [TAG_BITS-1:0]     tag_mem   [0:NUM_SETS-1][0:ASSOC-1];
  logic [31:0]             data_mem  [0:NUM_SETS-1][0:ASSOC-1][0:WORDS_PER_LINE-1];
  logic                    lru_q     [0:NUM_SETS-1]; // 0 = way 0 is LRU, 1 = way 1 is LRU

  // Performance counters (for waveform / report inspection)
  logic [31:0] hit_count_q;
  logic [31:0] miss_count_q;

  // Address breakdown
  logic [TAG_BITS-1:0]      req_tag;
  logic [SET_BITS-1:0]      req_set;
  logic [WORD_IDX_BITS-1:0] req_word_idx;
  logic [1:0]               req_byte_off;

  assign req_tag      = req_addr[31 : OFFSET_BITS + ((NUM_SETS > 1) ? SET_BITS : 0)];
  assign req_set      = (NUM_SETS > 1) ? req_addr[OFFSET_BITS +: SET_BITS] : '0;
  assign req_word_idx = req_addr[2 +: WORD_IDX_BITS];
  assign req_byte_off = req_addr[1:0];

  // Hit detection across ways
  logic [ASSOC-1:0]    way_hit_vec;
  logic                cache_hit;
  logic [WAY_BITS-1:0] hit_way;
  logic [WAY_BITS-1:0] victim_way;

  always_comb begin
    way_hit_vec = '0;
    hit_way     = '0;
    for (int w = 0; w < ASSOC; w++) begin
      if (valid_mem[req_set][w] && (tag_mem[req_set][w] == req_tag)) begin
        way_hit_vec[w] = 1'b1;
        hit_way        = WAY_BITS'(w);
      end
    end
    cache_hit = |way_hit_vec;
  end

  // Victim selection (prefer invalid way, else LRU for 2-way, else way 0)
  always_comb begin
    victim_way = (ASSOC > 1) ? WAY_BITS'(lru_q[req_set]) : '0;
    for (int w = ASSOC - 1; w >= 0; w--) begin
      if (!valid_mem[req_set][w]) begin
        victim_way = WAY_BITS'(w);
      end
    end
  end

  // Latched miss transaction state
  logic [TAG_BITS-1:0]      miss_tag_q;
  logic [TAG_BITS-1:0]      evict_tag_q;
  logic [SET_BITS-1:0]      miss_set_q;
  logic [WAY_BITS-1:0]      miss_way_q;
  logic [WORD_IDX_BITS-1:0] miss_word_idx_q;
  logic [1:0]               miss_byte_off_q;
  logic                     miss_we_q;
  logic [31:0]              miss_wdata_q;
  logic [1:0]               miss_size_q;
  logic [WORD_IDX_BITS-1:0] beat_q;

  // Helper function: extract byte/half/word from 32-bit line word
  function automatic logic [31:0] extract_rdata(
      input logic [31:0] raw_word,
      input logic [1:0]  byte_off,
      input logic [1:0]  size
  );
    logic [31:0] shifted;
    shifted = raw_word >> (byte_off * 8);
    unique case (size)
      2'b00:   return {24'd0, shifted[7:0]};
      2'b01:   return {16'd0, shifted[15:0]};
      default: return raw_word;
    endcase
  endfunction

  // Helper function: merge byte/half/word store into existing 32-bit line word
  function automatic logic [31:0] merge_wdata(
      input logic [31:0] old_word,
      input logic [31:0] new_data,
      input logic [1:0]  byte_off,
      input logic [1:0]  size
  );
    logic [31:0] res;
    res = old_word;
    unique case (size)
      2'b00: begin
        unique case (byte_off)
          2'b00: res[7:0]   = new_data[7:0];
          2'b01: res[15:8]  = new_data[7:0];
          2'b10: res[23:16] = new_data[7:0];
          2'b11: res[31:24] = new_data[7:0];
        endcase
      end
      2'b01: begin
        if (byte_off[1]) res[31:16] = new_data[15:0];
        else             res[15:0]  = new_data[15:0];
      end
      default: res = new_data;
    endcase
    return res;
  endfunction

  // Combinational outputs
  always_comb begin
    resp_ready    = 1'b0;
    resp_rdata    = 32'd0;
    mem_req_valid = 1'b0;
    mem_req_we    = 1'b0;
    mem_req_addr  = 32'd0;
    mem_req_wdata = 32'd0;

    unique case (state_q)
      S_IDLE: begin
        if (!req_valid) begin
          resp_ready = 1'b1;
        end else if (cache_hit) begin
          resp_ready = 1'b1;
          if (!req_we) begin
            resp_rdata = extract_rdata(
                data_mem[req_set][hit_way][req_word_idx],
                req_byte_off,
                req_size
            );
          end
        end
      end

      S_WRITEBACK: begin
        mem_req_valid = 1'b1;
        mem_req_we    = 1'b1;
        if (NUM_SETS > 1) begin
          mem_req_addr = {evict_tag_q, miss_set_q, beat_q, 2'b00};
        end else begin
          mem_req_addr = 32'({evict_tag_q, beat_q, 2'b00});
        end
        mem_req_wdata = data_mem[miss_set_q][miss_way_q][beat_q];
      end

      S_REFILL: begin
        mem_req_valid = 1'b1;
        mem_req_we    = 1'b0;
        if (NUM_SETS > 1) begin
          mem_req_addr = {miss_tag_q, miss_set_q, beat_q, 2'b00};
        end else begin
          mem_req_addr = 32'({miss_tag_q, beat_q, 2'b00});
        end
      end

      S_RESPOND: begin
        resp_ready = 1'b1;
        if (!miss_we_q) begin
          resp_rdata = extract_rdata(
              data_mem[miss_set_q][miss_way_q][miss_word_idx_q],
              miss_byte_off_q,
              miss_size_q
          );
        end
      end
    endcase
  end

  // Sequential FSM and storage updates
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q         <= S_IDLE;
      hit_count_q     <= 32'd0;
      miss_count_q    <= 32'd0;
      miss_tag_q      <= '0;
      evict_tag_q     <= '0;
      miss_set_q      <= '0;
      miss_way_q      <= '0;
      miss_word_idx_q <= '0;
      miss_byte_off_q <= 2'd0;
      miss_we_q       <= 1'b0;
      miss_wdata_q    <= 32'd0;
      miss_size_q     <= 2'd0;
      beat_q          <= '0;
      for (int s = 0; s < NUM_SETS; s++) begin
        lru_q[s] <= 1'b0;
        for (int w = 0; w < ASSOC; w++) begin
          valid_mem[s][w] <= 1'b0;
          dirty_mem[s][w] <= 1'b0;
          tag_mem[s][w]   <= '0;
          for (int k = 0; k < WORDS_PER_LINE; k++) begin
            data_mem[s][w][k] <= 32'd0;
          end
        end
      end
    end else begin
      unique case (state_q)
        S_IDLE: begin
          if (req_valid) begin
            if (cache_hit) begin
              hit_count_q <= hit_count_q + 32'd1;
              if (ASSOC == 2) begin
                lru_q[req_set] <= ~hit_way[0];
              end
              if (req_we) begin
                data_mem[req_set][hit_way][req_word_idx] <= merge_wdata(
                    data_mem[req_set][hit_way][req_word_idx],
                    req_wdata,
                    req_byte_off,
                    req_size
                );
                dirty_mem[req_set][hit_way] <= 1'b1;
              end
            end else begin
              // Cache miss: latch request and start writeback or refill
              miss_count_q    <= miss_count_q + 32'd1;
              miss_tag_q      <= req_tag;
              evict_tag_q     <= tag_mem[req_set][victim_way];
              miss_set_q      <= req_set;
              miss_way_q      <= victim_way;
              miss_word_idx_q <= req_word_idx;
              miss_byte_off_q <= req_byte_off;
              miss_we_q       <= req_we;
              miss_wdata_q    <= req_wdata;
              miss_size_q     <= req_size;
              beat_q          <= '0;
              if (valid_mem[req_set][victim_way] && dirty_mem[req_set][victim_way]) begin
                state_q <= S_WRITEBACK;
              end else begin
                state_q <= S_REFILL;
              end
            end
          end
        end

        S_WRITEBACK: begin
          if (mem_resp_ready) begin
            if (beat_q == WORD_IDX_BITS'(WORDS_PER_LINE - 1)) begin
              beat_q                        <= '0;
              dirty_mem[miss_set_q][miss_way_q] <= 1'b0;
              state_q                       <= S_REFILL;
            end else begin
              beat_q <= beat_q + WORD_IDX_BITS'(1);
            end
          end
        end

        S_REFILL: begin
          if (mem_resp_ready) begin
            data_mem[miss_set_q][miss_way_q][beat_q] <= mem_resp_rdata;
            if (beat_q == WORD_IDX_BITS'(WORDS_PER_LINE - 1)) begin
              valid_mem[miss_set_q][miss_way_q] <= 1'b1;
              tag_mem[miss_set_q][miss_way_q]   <= miss_tag_q;
              if (miss_we_q) begin
                data_mem[miss_set_q][miss_way_q][miss_word_idx_q] <= merge_wdata(
                    (miss_word_idx_q == beat_q)
                        ? mem_resp_rdata
                        : data_mem[miss_set_q][miss_way_q][miss_word_idx_q],
                    miss_wdata_q,
                    miss_byte_off_q,
                    miss_size_q
                );
                dirty_mem[miss_set_q][miss_way_q] <= 1'b1;
              end else begin
                dirty_mem[miss_set_q][miss_way_q] <= 1'b0;
              end
              beat_q  <= '0;
              state_q <= S_RESPOND;
            end else begin
              beat_q <= beat_q + WORD_IDX_BITS'(1);
            end
          end
        end

        S_RESPOND: begin
          if (ASSOC == 2) begin
            lru_q[miss_set_q] <= ~miss_way_q[0];
          end
          state_q <= S_IDLE;
        end
      endcase
    end
  end

  // ================= Bonus: Cache Assertions & Coverage =================
  logic prev_miss_idle_q;
  int unsigned ast_eval_cache_hit_q,  ast_trig_cache_hit_q,  ast_fail_cache_hit_q;
  int unsigned ast_eval_cache_miss_q, ast_trig_cache_miss_q, ast_fail_cache_miss_q;
  int unsigned ast_eval_cache_lru_q,  ast_trig_cache_lru_q,  ast_fail_cache_lru_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      prev_miss_idle_q <= 1'b0;
    end else begin
      prev_miss_idle_q <= (state_q == S_IDLE) && req_valid && !cache_hit;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ast_eval_cache_hit_q  <= 0; ast_trig_cache_hit_q  <= 0; ast_fail_cache_hit_q  <= 0;
      ast_eval_cache_miss_q <= 0; ast_trig_cache_miss_q <= 0; ast_fail_cache_miss_q <= 0;
      ast_eval_cache_lru_q  <= 0; ast_trig_cache_lru_q  <= 0; ast_fail_cache_lru_q  <= 0;
    end else begin
      // A cache hit must return the correct data from the matching way
      ast_eval_cache_hit_q <= ast_eval_cache_hit_q + 1;
      if ((state_q == S_IDLE) && req_valid && cache_hit && !req_we && (req_size == 2'b10)) begin
        ast_trig_cache_hit_q <= ast_trig_cache_hit_q + 1;
        if (resp_rdata != data_mem[req_set][hit_way][req_word_idx])
          ast_fail_cache_hit_q <= ast_fail_cache_hit_q + 1;
      end
      assert (!((state_q == S_IDLE) && req_valid && cache_hit && !req_we &&
                (req_size == 2'b10) &&
                (resp_rdata != data_mem[req_set][hit_way][req_word_idx])))
        else $error("Cache hit returned incorrect word data");

      // A cache miss must initiate the required writeback or refill operation
      ast_eval_cache_miss_q <= ast_eval_cache_miss_q + 1;
      if (prev_miss_idle_q) begin
        ast_trig_cache_miss_q <= ast_trig_cache_miss_q + 1;
        if (state_q != S_WRITEBACK && state_q != S_REFILL)
          ast_fail_cache_miss_q <= ast_fail_cache_miss_q + 1;
      end
      assert (!(prev_miss_idle_q && (state_q != S_WRITEBACK && state_q != S_REFILL)))
        else $error("Cache miss did not initiate writeback or refill");

      // Cache replacement must follow the implemented LRU policy when both ways are valid
      ast_eval_cache_lru_q <= ast_eval_cache_lru_q + 1;
      if (ASSOC == 2) begin
        if ((state_q == S_IDLE) && req_valid && !cache_hit && valid_mem[req_set][0] && valid_mem[req_set][1]) begin
          ast_trig_cache_lru_q <= ast_trig_cache_lru_q + 1;
          if (victim_way != WAY_BITS'(lru_q[req_set]))
            ast_fail_cache_lru_q <= ast_fail_cache_lru_q + 1;
        end
        assert (!((state_q == S_IDLE) && req_valid && !cache_hit &&
                  valid_mem[req_set][0] && valid_mem[req_set][1] &&
                  (victim_way != WAY_BITS'(lru_q[req_set]))))
          else $error("Cache replacement victim did not follow LRU policy");
      end

      // Functional coverage for cache hit, cache miss, and cache replacement/refill
      cover ((state_q == S_IDLE) && req_valid && cache_hit);
      cover ((state_q == S_IDLE) && req_valid && !cache_hit);
      cover ((state_q == S_REFILL) && mem_resp_ready);
    end
  end

endmodule : cache
