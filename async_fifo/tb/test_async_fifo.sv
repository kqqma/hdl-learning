`timescale 1ns/1ps
module tb_async_fifo;
  localparam int DEPTH = 4, WIDTH = 8;

  logic wclk = 0, rclk = 0, resetn = 0;
  logic wr_en = 0, rd_en = 0;
  logic [WIDTH-1:0] data_in = '0;
  logic [WIDTH-1:0] data_out;
  logic full, empty;

  async_fifo #(.DEPTH(DEPTH), .WIDTH(WIDTH)) dut (.*);

  always #5 wclk = ~wclk;   // 100 MHz
  always #7 rclk = ~rclk;   // ~71 MHz, different on purpose

  initial begin
    // reset: hold, release, then let both reset synchronizers come out
    repeat (3) @(posedge wclk);
    resetn <= 1;
    repeat (5) @(posedge wclk);
    repeat (5) @(posedge rclk);

    // TODO 1: write 0, 1, 2, ... until full
    for (int i = 0; i < DEPTH; i++) begin
        @(posedge wclk);
        wr_en <= 1;
        data_in <= i;
        @(posedge wclk);
        wr_en <= 0;
        end
    @(negedge wclk);
    if (!full) //full check
        $error("not full after DEPTH writes");
    // TODO 2: try one more write while full   -> should hit c_wr_when_full
    @(posedge wclk);
    wr_en <= 1;
    data_in <= 8'hFF;
    @(posedge wclk);
    wr_en <= 0;

    repeat(3) @(posedge rclk); //wait for value to settle through synchronizer
    for (int i = 0; i < DEPTH; i++) begin
    rd_en <= 1;
    @(posedge rclk);
    rd_en <= 0;
    @(negedge rclk);
    $display("%0d", data_out);
    if (data_out !== i) 
        $error("expected %0d got %0d", i, data_out);
    end

    @(posedge rclk);
    rd_en <= 1;
    @(posedge rclk);
    rd_en <= 0;

    repeat (10) @(posedge rclk);
    $display("TB done");
    $finish;
  end
endmodule
