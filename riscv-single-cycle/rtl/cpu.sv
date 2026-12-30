`default_nettype none
module cpu (
    input wire logic clk,
    input wire logic reset,
    input wire logic uart_busy, 
    output logic uart_we,
    output logic [7:0] uart_data
);

(* dont_touch = "true" *) logic [31:0] instr;
//wire declarations
logic [31:0] rd1, rd2, Result, SrcA, SrcB, ALUResult, imm_ext, store_wdata, mem_word, load_data, load_word;
logic [3:0] ALUControl, be;
logic [2:0] imm_src;
logic [1:0] alusrc_a, resultsrc, PCSrc;
logic z, n, c, v, regwrite, memwrite, alusrc, branch, jump, jalr, taken, dmem_we;

//write enable and uart declarations 
assign dmem_we = (memwrite && !ALUResult[28]);
assign uart_we = (memwrite && ALUResult[28]);
assign uart_data = rd2[7:0];
assign load_word = (ALUResult[28]) ? {31'b0, uart_busy} : mem_word;
//pc declarations
logic [31:0] pc;
logic [31:0] pc_next;
logic [31:0] pc_plus4;
logic [31:0] pc_target; // PC + imm

assign pc_plus4 = pc + 4;
assign pc_target = pc + imm_ext;
always_comb begin
case (PCSrc)
    2'b00: pc_next = pc_plus4;
    2'b01: pc_next = pc_target;
    2'b10: pc_next = ALUResult & ~1;
    default: pc_next = pc;

endcase
end


always_ff @(posedge clk) begin
    if (reset) begin
        pc <= 0;
    end else begin
        pc <= pc_next;
    end
end


//pcsrc assignments
assign PCSrc[1] = jalr;
assign PCSrc[0] = (branch & taken) | jump; 

always_comb begin
//alu a 
case(alusrc_a)
    2'b00: SrcA = rd1;
    2'b01: SrcA = '0;
    2'b10: SrcA = pc;
    default: SrcA = '0;
endcase

//writeback mux
case(resultsrc) 
    2'b00: Result = ALUResult;
    2'b01: Result = load_data;
    2'b10: Result = pc_plus4;
    default: Result = '0;
endcase
end
//alu b 
assign SrcB = (alusrc) ? imm_ext : rd2;

regfile u_regfile (
    .clk(clk), 
    .we(regwrite), 
    .rs1_addr (instr[19:15]),
    .rs2_addr (instr[24:20]),
    .rd_addr (instr[11:7]),
    .wd (Result),
    .rd1 (rd1),
    .rd2 (rd2)
);

alu u_alu (
    .a(SrcA), 
    .b(SrcB), 
    .op(ALUControl), 
    .y(ALUResult), 
    .z(z),
    .n(n),
    .c(c),
    .v(v)
    );

imm_gen u_imm_gen (
    .instr(instr), 
    .imm_src(imm_src),
    .imm(imm_ext)
);

control u_control (
    .instr(instr),
    .regwrite(regwrite),
    .imm_src(imm_src),
    .alusrc(alusrc),
    .memwrite(memwrite),
    .branch(branch),
    .jump(jump),
    .resultsrc(resultsrc),
    .alusrc_a(alusrc_a),
    .alu(ALUControl),
    .jalr(jalr)
);

branch_unit u_branch_unit (
    .funct3(instr[14:12]),
    .z(z),
    .n(n),
    .c(c),
    .v(v),
    .taken(taken)
);

imem u_imem (
    .addr(pc),
    .instr(instr)
);

dmem u_dmem (
    .clk(clk),
    .we(dmem_we),
    .be(be), 
    .addr(ALUResult),
    .wd(store_wdata),
    .rd(mem_word)
);

store_unit u_store_unit (
    .rs2(rd2), 
    .offset(ALUResult[1:0]),
    .funct3(instr[14:12]),
    .wdata(store_wdata),
    .be(be)
);

load_unit u_load_unit (
    .word(load_word),
    .offset(ALUResult[1:0]),
    .funct3(instr[14:12]),
    .data(load_data)
);

endmodule
`default_nettype wire
