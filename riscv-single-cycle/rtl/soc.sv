`default_nettype none
module soc #(
    parameter int clk_freq = 50_000_000,
    parameter int baud = 115_200
)(
    input wire logic clk,
    input wire logic reset,
    output logic tx
);

    logic uart_we, uart_busy, resetn;
    logic [7:0] uart_data;
    assign resetn = !reset;
    cpu u_cpu (
        .clk(clk),
        .reset(reset),
        .uart_busy(uart_busy),
        .uart_we(uart_we),
        .uart_data (uart_data)
    );

    uart_tx #(.clk_freq(clk_freq), .baud(baud)) u_uart_tx (
        .clk(clk),
        .resetn(resetn),
        .tx_start(uart_we),
        .tx_data(uart_data),
        .tx(tx),
        .tx_busy(uart_busy)
    );

endmodule
`default_nettype wire
