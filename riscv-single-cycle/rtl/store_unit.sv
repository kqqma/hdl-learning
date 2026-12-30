`default_nettype none

module store_unit (
    input wire logic [31:0] rs2, // register value to store
    input wire logic [1:0]  offset, // addr[1:0]
    input wire logic [2:0]  funct3,
    output logic [31:0] wdata, // data to write 
    output logic [3:0]  be // which byte of memory to write
);

    always_comb begin
        case (funct3)
            3'b000: begin   // sb
                wdata = {4{rs2[7:0]}};
                be = 4'b0001 << offset; 
            end
            3'b001: begin
                wdata = {2{rs2[15:0]}};
                be = 4'b0011 << offset; 
            end
            3'b010: begin   // sw
                wdata = rs2;
                be = 4'b1111; 
            end
            default: begin
                wdata = 32'bx;
                be    = 4'b0000; // unknown store: write nothing
            end
        endcase
    end

endmodule

`default_nettype wire
