`default_nettype none
module top (
    input  wire logic clk_100mhz,   // board oscillator
    input  wire logic cpu_resetn,   // reset button, active-low
    output logic      uart_tx_pin   // to the USB-UART chip
);

    logic clk_50, locked, reset_raw;

    clk_wiz_1 u_clk (
        .clk_in1  (clk_100mhz),
        .clk_out1 (clk_50),
        .locked   (locked)
    );

    assign reset_raw = !cpu_resetn || !locked;

    // 2-FF synchronizer, starts at 1 so the CPU is held at power-on
    logic reset_meta = 1'b1;
    logic reset_sync = 1'b1;
    always_ff @(posedge clk_50) begin
        reset_meta <= reset_raw;
        reset_sync <= reset_meta;
    end

    soc #(.clk_freq(50_000_000), .baud(115_200)) u_soc (
        .clk   (clk_50),
        .reset (reset_sync),
        .tx    (uart_tx_pin)
    );

endmodule
`default_nettype wire