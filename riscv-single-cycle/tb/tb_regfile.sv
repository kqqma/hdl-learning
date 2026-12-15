`timescale 1ns/1ps

module tb_regfile;
//initialize
logic clk = 0;
logic we = 0;
logic [4:0] rs1_addr = '0;
logic [4:0] rs2_addr = '0;
logic [4:0] rd_addr = '0;
logic [31:0] wd = '0;

//dut outputs
logic [31:0] rd1, rd2; //these are not initialized since the dut drives them


regfile dut (.*);

// tb/regfile_bind.sv
bind regfile regfile_sva u_sva (.*);

always #5 clk = ~clk;   // 100 MHz


  logic [31:0] model [32];

  // model mirrors the DUT's write rule, at the same edge
  always @(posedge clk)
    if (we && (rd_addr != 0))
      model[rd_addr] <= wd;

  initial begin
  logic [31:0] exp1, exp2;
    // Phase 1: write every register 1..31 once, so nothing is X
    for (int r = 1; r < 32; r++) begin
        @(negedge clk);
        we <= 1;
        rd_addr <= r;
        wd <= $urandom;
        
        //check that the rd1/2 driven 
        //put value of model[rs_address] into exp1 or 0 if address is 0
        exp1 = (rs1_addr == 0) ? 32'b0 : model[rs1_addr];
        exp2 = (rs2_addr == 0) ? 32'b0 : model[rs2_addr];

        if (rd1 !==  exp1) 
            $error("tb and register file rd1 dont match for");
        if (rd2 !==  exp2) 
            $error("tb and register file rd2 dont match");
    end

    // Phase 2: random traffic + checking
    repeat (5000) begin
        @(negedge clk);
            exp1 = (rs1_addr == 0) ? 32'b0 : model[rs1_addr];
        exp2 = (rs2_addr == 0) ? 32'b0 : model[rs2_addr];

        if (rd1 !==  exp1) 
            $error("rd1: rs1_addr=%0d got=%h exp=%h", rs1_addr, rd1, exp1);
        if (rd2 !==  exp2) 
            $error("rd2: rs2_addr=%0d got=%h exp=%h", rs2_addr, rd2, exp2);


    we <= $urandom_range(0, 1);
    rs1_addr <= $urandom_range(0,31);
    rs2_addr <= $urandom_range(0,31);
    rd_addr <= $urandom_range(0,31);
    wd <= $urandom;
    end

    $display("PASS (if no errors above)");
    $finish;
  end

  endmodule
