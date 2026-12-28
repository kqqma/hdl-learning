module imem (
  input logic [31:0] addr,
  output logic [31:0] instr
);

logic [31:0] mem [4096];

initial $readmemh("program.hex", mem);
assign instr = mem[addr[13:2]];

endmodule
