module dmem (
  input logic clk,
  input logic we, // memwrite
  input logic [31:0] addr,
  input logic [31:0] wd,
  input logic [3:0] be,
  output logic [31:0] rd
);

//256 32bit memory words
logic [31:0] mem [4096];
//4096 address now
logic [11:0] row;
assign row = addr[13:2];

//gives data memory starting content
initial $readmemh("data.hex", mem);

assign rd = mem[row];


always_ff @(posedge clk) begin
    if (we) begin
      if (be[0]) 
        mem[row][7:0] <= wd[7:0];
      if (be[1]) 
        mem[row][15:8] <= wd[15:8];
      if (be[2]) 
        mem[row][23:16] <= wd[23:16];
      if (be[3]) 
        mem[row][31:24] <= wd[31:24];
    end
end
endmodule
