module imm_gen (
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [31:0] instr, 
  // [6:0] = opcode, never part of an immediate
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic [2:0]  imm_src,   // from main decoder
  output logic [31:0] imm
);
always_comb begin
case (imm_src)
//r
    3'b000: imm = '0;
//i
    3'b001: imm = {{20{instr[31]}}, instr[31:20]};
//s 
    3'b010: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
//b
    3'b011: imm = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
//u
    3'b100: imm = {instr[31:12], {12{1'b0}}};
//j 
    3'b101: imm = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
    default: imm = '0;
endcase
end

endmodule
