// ============================================================
// hazard_unit.sv — Phase 1: Forwarding & Load-Use Hazard Unit
// ------------------------------------------------------------
// Combinational hazard detection and forwarding control:
//   1. Forwarding (fwd_a_sel, fwd_b_sel):
//      - 2'b01: EX/MEM -> EX (highest priority; youngest producer)
//      - 2'b10: MEM/WB -> EX (older producer / load result)
//      - 2'b00: No forwarding (use ID/EX register operand)
//      Writes targeting x0 (rd == 5'd0) are never forwarded.
//
//   2. Load-Use Stall (stall_if, stall_id, bubble_ex):
//      When a valid load in EX writes a non-zero destination
//      matching rs1 or rs2 of the instruction in ID, freeze IF
//      and IF/ID and inject a 1-cycle bubble into ID/EX.
// ============================================================
module hazard_unit import rv32i_pkg::*; (
    input  logic [4:0] id_rs1_addr,
    input  logic [4:0] id_rs2_addr,

    input  logic [4:0] idex_rs1_addr,
    input  logic [4:0] idex_rs2_addr,
    input  logic [4:0] idex_rd_addr,
    input  logic       idex_mem_read,

    input  logic [4:0] exmem_rd_addr,
    input  logic       exmem_reg_write,

    input  logic [4:0] memwb_rd_addr,
    input  logic       memwb_reg_write,

    output logic [1:0] fwd_a_sel,
    output logic [1:0] fwd_b_sel,
    output logic       stall_if,
    output logic       stall_id,
    output logic       bubble_ex
);

  logic load_use_hazard;

  always_comb begin
    // Defaults (guarantee latch-free combinational logic)
    fwd_a_sel = 2'b00;
    fwd_b_sel = 2'b00;

    // 1. Forwarding for Operand A (rs1 in EX): EX/MEM > MEM/WB, ignore x0
    if (exmem_reg_write && (exmem_rd_addr != 5'd0) && (exmem_rd_addr == idex_rs1_addr)) begin
      fwd_a_sel = 2'b01;
    end else if (memwb_reg_write && (memwb_rd_addr != 5'd0) && (memwb_rd_addr == idex_rs1_addr)) begin
      fwd_a_sel = 2'b10;
    end

    // 2. Forwarding for Operand B (rs2 in EX / store_data): EX/MEM > MEM/WB, ignore x0
    if (exmem_reg_write && (exmem_rd_addr != 5'd0) && (exmem_rd_addr == idex_rs2_addr)) begin
      fwd_b_sel = 2'b01;
    end else if (memwb_reg_write && (memwb_rd_addr != 5'd0) && (memwb_rd_addr == idex_rs2_addr)) begin
      fwd_b_sel = 2'b10;
    end

    // 3. 1-Cycle Load-Use Hazard Detection (ignore loads targeting x0)
    load_use_hazard = idex_mem_read &&
                      (idex_rd_addr != 5'd0) &&
                      ((idex_rd_addr == id_rs1_addr) || (idex_rd_addr == id_rs2_addr));

    stall_if  = load_use_hazard;
    stall_id  = load_use_hazard;
    bubble_ex = load_use_hazard;
  end

endmodule : hazard_unit
