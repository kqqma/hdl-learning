module regfile_sva (
  input  logic        clk,
  input  logic        we,        // RegWrite
  input  logic [4:0]  rs1_addr,  // instr[19:15]
  input  logic [4:0]  rs2_addr,  // instr[24:20]
  input  logic [4:0]  rd_addr,   // instr[11:7]
  input  logic [31:0] wd,        // write data (from ResultSrc mux)
  input logic [31:0] rd1,       // value of rs1
  input logic [31:0] rd2,        // value of rs2
  input logic [31:0] regs [32]
);

  a_read_zero: assert property (@(posedge clk) 
    (rs1_addr == 0) |-> rd1 == 0)
    else $error("a_read_zero: rd1=%0d rd1 is not zero", rd1);

    
  a_read_zero_two: assert property (@(posedge clk) 
    (rs2_addr == 0) |-> rd2 == 0)
    else $error("a_read_zero_two: rd2=%0d rd2 is not zero", rd2);

    a_write_lands: assert property (@(posedge clk)
        (we && (rd_addr != 0)) |=> regs[$past(rd_addr)] == $past(wd))
        else $error("write did not land");
        
  for (genvar i = 0; i < 32; i++) begin : g_no_write
    a_no_write: assert property (@(posedge clk)
      !(we && rd_addr == i && i != 0) |=> regs[i] === $past(regs[i]))
      else $error("x%0d changed without being written", i);
  end
    
    a_zero_reg: assert property (@(posedge clk)
        regs[0] === $past(regs[0]))
        else $error("zero reg value changed");

endmodule
