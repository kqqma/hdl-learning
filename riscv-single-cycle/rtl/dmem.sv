module dmem (
  input logic clk,
  input logic we, // memwrite
  input logic [31:0] addr,
  input logic [31:0] wd,
  output logic [31:0] rd
);

//256 32bit memory words
logic [31:0] mem [256];

assign rd = mem[addr[9:2]];

always_ff @(posedge clk) begin
    if (we) begin
    mem[addr[9:2]] <= wd;
    end
end
endmodule
