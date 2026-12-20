module control (
  input logic [31:0] instr,
  output logic [2:0] imm_src,
  output logic regwrite, 
  output logic alusrc, //0 for reg, 1 for imm
  output logic memwrite,
  output logic branch,
  output logic jump, 
  output logic [1:0] resultsrc, 
  output logic [3:0] alu,
  output logic [1:0] alusrc_a,
  output logic jalr
);
logic [6:0] opcode;
assign opcode = instr[6:0];

logic [1:0] aluop;



always_comb begin

case (opcode)
  7'b0110011: begin  // OP (R-type)
    imm_src = 3'b000;   // no immediate
    regwrite = 1;
    alusrc = 0;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b00;
    aluop = 2'b01;
    alusrc_a = 2'b00;
    jalr = 0;
    end
  
  7'b0010011: begin  // OP IMM
    imm_src = 3'b001;   //I
    regwrite = 1;
    alusrc = 1;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b00;
    aluop = 2'b11;
    alusrc_a = 2'b00;
    jalr = 0;
    end

  7'b0000011: begin  // LOAD
    imm_src = 3'b001;   //I
    regwrite = 1;
    alusrc = 1;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b01;
    aluop = 2'b00;
    alusrc_a = 2'b00;
    jalr = 0;
    end

  7'b0100011: begin  // STORE
    imm_src = 3'b010;   //S
    regwrite = 0;
    alusrc = 1;
    memwrite = 1;
    branch = 0;
    jump = 0;
    resultsrc = 2'b01;
    aluop = 2'b00;
    alusrc_a = 2'b00;
    jalr = 0;
    end

   7'b1100011: begin  // BEQ
    imm_src = 3'b011;   //B
    regwrite = 0;
    alusrc = 0;
    memwrite = 0;
    branch = 1;
    jump = 0;
    resultsrc = 'x;
    aluop = 2'b10;
    alusrc_a = 2'b00;
    jalr = 0;
    end

    7'b1101111: begin  // JAL
    imm_src = 3'b101;   //J
    regwrite = 1; //writes ra
    alusrc = 'x;
    memwrite = 0;
    branch = 0;
    jump = 1;
    resultsrc = 2'b10;
    aluop = 'x;
    alusrc_a = 'x;
    jalr = 0;
    end

    7'b1100111: begin  // JALR
    imm_src = 3'b001;   //I
    regwrite = 1; //writes ra
    alusrc = 1;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b10;
    aluop = 2'b00;
    alusrc_a = 2'b00;
    jalr = 1;
    end

    7'b0110111: begin  // LUI
    imm_src = 3'b100;   //U
    regwrite = 1; //writes rd
    alusrc = 1;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b00;
    aluop = 2'b00;
    alusrc_a = 2'b01;
    jalr = 0;
    end

    7'b0010111: begin  // AUIPC
    imm_src = 3'b100;   //U
    regwrite = 1; //writes rd
    alusrc = 1;
    memwrite = 0;
    branch = 0;
    jump = 0;
    resultsrc = 2'b00;
    aluop = 00;
    alusrc_a = 2'b10;
    jalr = 0;
    end

    default: begin
    imm_src = 3'b000;
    regwrite = 0;
    alusrc = 'x;
    memwrite = '0;
    resultsrc = 'x;
    branch = 0;
    jump = 0;
    aluop = 'x;
    alusrc_a = 2'b00;
    jalr = 0;
    end
endcase

  case (aluop) 
    2'b11: begin
      alu = (instr[14:12] == 3'b101) ? {instr[30], instr[14:12]}  : {1'b0, instr[14:12]};
    end
    2'b10: begin
      alu = 4'b1000;
    end
    2'b01: begin
      alu = {instr[30], instr[14:12]};
    end
    2'b00: begin
      alu = 4'b0000;
    end
    default: begin
      alu = 'x;
    end
  endcase
end

endmodule
