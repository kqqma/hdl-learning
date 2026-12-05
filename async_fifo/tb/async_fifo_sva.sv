// async_fifo_sva.sv
// SVA checker for async_fifo. Verification-only: do NOT add this file to synthesis.
// Attached to every async_fifo instance by the bind statement at the bottom of this file.
//
// Naming: a_ = assert, m_ = assume, c_ = cover

module async_fifo_sva #(parameter int AW = 2) (
  // write domain
  input logic        wclk,
  input logic        wrst_n_sync,
  input logic        wr_en,
  input logic        full,
  input logic [AW:0] wr_ptr,
  input logic [AW:0] wr_gray,
  // read domain
  input logic        rclk,
  input logic        rrst_n_sync,
  input logic        rd_en,
  input logic        empty,
  input logic [AW:0] rd_ptr,
  input logic [AW:0] rd_gray
);

  // ---------------- write domain (wclk) ----------------

  // A push advances the binary pointer by exactly 1 (1'b1 so it wraps at AW+1 bits)
  a_wr_inc: assert property (@(posedge wclk) disable iff (!wrst_n_sync)
    (wr_en && !full) |=> wr_ptr == $past(wr_ptr) + 1'b1)
    else $error("a_wr_inc: wr_ptr=%0d after push", wr_ptr);

  // No push -> pointer holds (this is also the overflow protection when full)
  a_wr_hold: assert property (@(posedge wclk) disable iff (!wrst_n_sync)
    !(wr_en && !full) |=> $stable(wr_ptr))
    else $error("a_wr_hold: wr_ptr moved without a push");

  // Gray pointer changes at most one bit per wclk
  a_wr_gray_1bit: assert property (@(posedge wclk) disable iff (!wrst_n_sync)
    $onehot0(wr_gray ^ $past(wr_gray)))
    else $error("a_wr_gray_1bit: wr_gray=%b changed >1 bit", wr_gray);

  // Invariant: Gray register always matches the Gray code of the binary pointer
  a_wr_gray: assert property (@(posedge wclk) disable iff (!wrst_n_sync)
    wr_gray == (wr_ptr ^ (wr_ptr >> 1)))
    else $error("a_wr_gray: wr_ptr=%b wr_gray=%b", wr_ptr, wr_gray);

  // Input rule: wr_en is never X/Z
  m_wr_en_known: assume property (@(posedge wclk) disable iff (!wrst_n_sync)
    !$isunknown(wr_en));

  // Did the test ever try to write into a full FIFO?
  // XSim ignores cover property, so count the event by hand as well
  c_wr_when_full: cover property (@(posedge wclk) disable iff (!wrst_n_sync)
    wr_en && full);
  int n_wr_when_full = 0;
  always @(posedge wclk)
    if (wrst_n_sync && wr_en && full) n_wr_when_full++;

  // ---------------- read domain (rclk) ----------------


  a_rd_inc: assert property (@(posedge rclk) disable iff (!rrst_n_sync)
    (rd_en && !empty) |=> rd_ptr == $past(rd_ptr) + 1'b1)
    else $error("a_rd_inc: rd_ptr=%0d after pop", rd_ptr);

a_rd_hold: assert property (@(posedge rclk) disable iff (!rrst_n_sync)
  !(rd_en && !empty) |=> $stable(rd_ptr))
    else $error("a_rd_hold: rd_ptr moved without an accepted read");
  // Read Gray pointer changes at most one bit per rclk
  a_rd_gray_1bit: assert property (@(posedge rclk) disable iff (!rrst_n_sync)
    $onehot0(rd_gray ^ $past(rd_gray)))
    else $error("a_rd_gray_1bit: rd_gray=%b changed >1 bit", rd_gray);
    
  // Invariant: read Gray register matches the Gray code of the binary pointer
  a_rd_gray: assert property (@(posedge rclk) disable iff (!rrst_n_sync)
    rd_gray == (rd_ptr ^ (rd_ptr >> 1)))
    else $error("a_rd_gray: rd_ptr=%b rd_gray=%b", rd_ptr, rd_gray);
    

  // Input rule: rd_en is never X/Z
  m_rd_en_known: assume property (@(posedge rclk) disable iff (!rrst_n_sync)
    !$isunknown(rd_en));

  // Did the FIFO ever drain back to empty after holding data?
  c_drained: cover property (@(posedge rclk) disable iff (!rrst_n_sync)
    $rose(empty));
  int   n_drained = 0;
  logic empty_q   = 1'b1;
  always @(posedge rclk) begin
    empty_q <= empty;
    if (rrst_n_sync && empty && !empty_q) n_drained++;   // hand-written $rose(empty)
  end

  c_rd_when_empty: cover property (@(posedge rclk) disable iff (!rrst_n_sync)
    rd_en && empty);
  int n_rd_when_empty = 0;
  always @(posedge rclk)
    if (rrst_n_sync && rd_en && empty) n_rd_when_empty++;
  // Coverage report at end of sim; 0 means the test never reached that state
  final begin
    $display("COVER c_wr_when_full: %0d hits", n_wr_when_full);
    $display("COVER c_drained:      %0d hits", n_drained);
    $display("COVER c_rd_when_empty: %0d hits", n_rd_when_empty);
  end

  // ---------------- experiment (expected to FAIL when rclk >> wclk) ----------------
  // Uncomment, add rd_sync3 to the port list, and run with rclk ~3x faster than wclk.
  // a_rd_sync3_1bit: assert property (@(posedge wclk) disable iff (!wrst_n_sync)
  //   $onehot0(rd_sync3 ^ $past(rd_sync3)));

endmodule

// Instantiate async_fifo_sva inside EVERY async_fifo instance, from the outside.
// .* connects each checker port to the async_fifo signal with the same name
// (internal signals like push and wr_gray included). AW resolves to async_fifo's localparam.
bind async_fifo async_fifo_sva #(.AW(AW)) u_sva (.*);