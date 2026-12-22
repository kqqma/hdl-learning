module imem (
  input logic [31:0] addr,
  output logic [31:0] instr
);

logic [31:0] mem [256];

initial $readmemh("program.hex", mem);
assign instr = mem[addr[9:2]];

endmodule
