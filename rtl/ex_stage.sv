// ============================================================
// ex_stage.sv — ALU, forwarding muxes, JAL/JALR + Phase 2
// branch condition resolution, and misaligned access check.
//
// fwd_a_sel / fwd_b_sel encodings (from hazard_unit.sv):
//   2'b00 = no forwarding (use ID/EX register value)
//   2'b01 = forward from EX/MEM stage
//   2'b10 = forward from MEM/WB stage
// ============================================================
module ex_stage import rv32i_pkg::*; (
    input  ctrl_t       ctrl,
    input  logic [31:0] pc,
    input  logic [31:0] rs1_data,
    input  logic [31:0] rs2_data,
    input  logic [31:0] imm,
    input  logic [1:0]  fwd_a_sel,
    input  logic [1:0]  fwd_b_sel,
    input  logic [31:0] fwd_exmem_data,
    input  logic [31:0] fwd_memwb_data,
    output logic [31:0] alu_result,
    output logic [31:0] store_data,
    output logic [31:0] jump_target,
    output logic        jump_taken,
    output logic [31:0] branch_target,
    output logic        branch_taken,
    output logic        misaligned_exc,
    output logic        inst_misaligned_exc
);

  logic [31:0] rs1_fwd, rs2_fwd;
  logic [31:0] op_a, op_b;

  // Step 1: Operand forwarding muxes (EX/MEM > MEM/WB > ID/EX)
  always_comb begin
    unique case (fwd_a_sel)
      2'b01:   rs1_fwd = fwd_exmem_data;
      2'b10:   rs1_fwd = fwd_memwb_data;
      default: rs1_fwd = rs1_data;
    endcase
    unique case (fwd_b_sel)
      2'b01:   rs2_fwd = fwd_exmem_data;
      2'b10:   rs2_fwd = fwd_memwb_data;
      default: rs2_fwd = rs2_data;
    endcase
  end

  assign store_data = rs2_fwd;

  // Step 2: ALU input selection and execution
  always_comb begin
    op_a = (ctrl.opa_sel == OP_A_PC)  ? pc  : rs1_fwd;
    op_b = (ctrl.opb_sel == OP_B_IMM) ? imm : rs2_fwd;
  end

  alu alu_inst (
      .op    (ctrl.alu_op),
      .a     (op_a),
      .b     (op_b),
      .result(alu_result)
  );

  // Step 3: Unconditional JAL / JALR target resolution
  //   JAL target  = PC + imm
  //   JALR target = (rs1_fwd + imm) & ~1
  always_comb begin
    jump_taken = ctrl.is_jump;
    if (ctrl.opa_sel == OP_A_RS1) jump_target = (rs1_fwd + imm) & ~32'd1;
    else                          jump_target = pc + imm;
  end

  // Step 4: Phase 2 conditional branch comparator (uses forwarded operands)
  //   Evaluates all 6 RV32I branch funct3 conditions and computes PC + imm.
  logic branch_cond;

  always_comb begin
    unique case (ctrl.branch_funct3)
      3'b000:  branch_cond = (rs1_fwd == rs2_fwd);                   // BEQ
      3'b001:  branch_cond = (rs1_fwd != rs2_fwd);                   // BNE
      3'b100:  branch_cond = ($signed(rs1_fwd) <  $signed(rs2_fwd)); // BLT
      3'b101:  branch_cond = ($signed(rs1_fwd) >= $signed(rs2_fwd)); // BGE
      3'b110:  branch_cond = (rs1_fwd <  rs2_fwd);                   // BLTU
      3'b111:  branch_cond = (rs1_fwd >= rs2_fwd);                   // BGEU
      default: branch_cond = 1'b0;
    endcase
    branch_taken  = ctrl.is_branch && branch_cond;
    branch_target = pc + imm;
  end

  // Step 5: Phase 2 alignment checks for precise exceptions
  //   - Data access misalignment: halfword requires addr[0]==0, word requires addr[1:0]==00
  //   - Instruction target misalignment: taken jump/branch target[1:0] != 00
  logic [31:0] resolved_target;
  assign resolved_target = jump_taken ? jump_target : branch_target;

  always_comb begin
    misaligned_exc = 1'b0;
    if (ctrl.mem_read || ctrl.mem_write) begin
      unique case (ctrl.mem_size)
        2'b01:   misaligned_exc = alu_result[0];
        2'b10:   misaligned_exc = (alu_result[1:0] != 2'b00);
        default: misaligned_exc = 1'b0;
      endcase
    end
    inst_misaligned_exc = (jump_taken || branch_taken) && (resolved_target[1:0] != 2'b00);
  end

endmodule : ex_stage
