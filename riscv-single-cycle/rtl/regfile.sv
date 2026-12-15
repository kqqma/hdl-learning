module regfile (
  input  logic        clk,
  input  logic        we,        // RegWrite
  input  logic [4:0]  rs1_addr,  // instr[19:15]
  input  logic [4:0]  rs2_addr,  // instr[24:20]
  input  logic [4:0]  rd_addr,   // instr[11:7]
  input  logic [31:0] wd,        // write data (from ResultSrc mux)
  output logic [31:0] rd1,       // value of rs1
  output logic [31:0] rd2        // value of rs2
);

//32 32bit registers
logic [31:0] regs [32];
assign rd1 = (rs1_addr == 0) ? '0 : regs[rs1_addr];
assign rd2 = (rs2_addr == 0) ? '0 : regs[rs2_addr];

always_ff @(posedge clk) begin
    if (we && (rd_addr != 0)) begin
    regs[rd_addr] <= wd;
    end
end
endmodule
