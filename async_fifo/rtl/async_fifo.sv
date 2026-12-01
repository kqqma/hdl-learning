module async_fifo #(
    parameter int DEPTH = 4,
    parameter int WIDTH = 8
)(
    input logic wclk, //write clock
    input logic rclk, //read clock
    input logic resetn,
    input logic wr_en,
    input logic [WIDTH-1:0] data_in, 
    input logic rd_en,

    output logic [WIDTH-1:0] data_out,
    output logic full, 
    output logic empty
);
localparam int AW = (DEPTH > 1) ? $clog2(DEPTH) : 1;
`ifndef SYNTHESIS
initial begin
    if (DEPTH < 4 || ((DEPTH & (DEPTH-1)) != 0) )
        $fatal(1, "async_fifo: DEPTH must be a power of 2 and >= 4");
end
`endif
//pointer signals
logic [AW:0] wr_ptr, wr_ptr_next, wr_gray_next;
logic [AW:0] rd_ptr, rd_ptr_next, rd_gray_next; 

assign wr_gray_next = wr_ptr_next ^ (wr_ptr_next >> 1);
assign rd_gray_next = rd_ptr_next ^ (rd_ptr_next >> 1);

logic [AW:0] wr_gray, wr_sync2, wr_sync3;
logic [AW:0] rd_gray, rd_sync2, rd_sync3;

logic [WIDTH-1:0] mem [DEPTH];

//accepted push / pop request
logic push, pop;
assign push = (wr_en && !full);
assign pop = (rd_en && !empty);
assign wr_ptr_next = wr_ptr + { {AW{1'b0}}, push };
assign rd_ptr_next = rd_ptr + { {AW{1'b0}}, pop };

logic wrst_sync1, wrst_n_sync, rrst_sync1, rrst_n_sync;

//async assert, sync deassert, one per domain
always_ff @(posedge wclk or negedge resetn) begin
    if (!resetn) begin
        wrst_sync1 <= 0;
        wrst_n_sync <= 0;
    end else begin
        wrst_sync1 <= 1'b1;
        wrst_n_sync <= wrst_sync1;
    end
end    

always_ff @(posedge rclk or negedge resetn) begin
    if (!resetn) begin
        rrst_sync1 <= 0;
        rrst_n_sync <= 0;
    end else begin
        rrst_sync1 <= 1'b1;
        rrst_n_sync <= rrst_sync1;
    end
end    
                

// write-side registers: binary + Gray pointer, read-pointer synchronizer, registered full (full = 0 on reset)
always_ff @(posedge wclk or negedge wrst_n_sync) begin
    if (!wrst_n_sync) begin
    full <= 0;
    wr_gray <= 0;
    rd_sync2 <= 0;
    rd_sync3 <= 0;
    wr_ptr <= 0;
    end else begin
    wr_ptr <= wr_ptr_next;
    wr_gray <= wr_gray_next;
    rd_sync2 <= rd_gray;
    rd_sync3 <= rd_sync2;
    full <= (wr_gray_next[AW-2:0] == rd_sync3[AW-2:0] && wr_gray_next[AW:AW-1] == ~rd_sync3[AW:AW-1]);
    end
end
// read-side registers: Gray pointer, write-pointer synchronizer, registered empty (empty = 1 on reset)
always_ff @(posedge rclk or negedge rrst_n_sync) begin
    if (!rrst_n_sync) begin
    empty <= 1;
    rd_gray <= 0;
    wr_sync2 <= 0;
    wr_sync3 <= 0;
    rd_ptr <= 0;
    end else begin
    rd_ptr <= rd_ptr_next;
    rd_gray <= rd_gray_next;
    wr_sync2 <= wr_gray;
    wr_sync3 <= wr_sync2;
    empty <= (wr_sync3 == rd_gray_next);

    end
end

// memory is written at the current wr_ptr on a push, and read at the current rd_ptr on a pop 
// one cycle of read latency.
always_ff @(posedge wclk) begin
    if (push) begin
    mem[wr_ptr[AW-1:0]] <= data_in; 
    end
end
always_ff @(posedge rclk) begin
    if (pop) begin
    data_out <= mem[rd_ptr[AW-1:0]]; 
    end
end

endmodule
