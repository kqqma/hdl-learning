`default_nettype none

module load_unit (
    input wire logic [31:0] word,
    input wire logic [1:0]  offset, // addr[1:0]
    input wire logic [2:0]  funct3,
    output logic [31:0] data // value for rd
);

    logic [7:0]  b;   // selected byte
    logic [15:0] h;   // selected halfword

    assign b = (offset[1]) ? ((offset[0]) ? word[31:24] : word[23:16]) : (offset[0] ? word[15:8] : word[7:0]);
    assign h = offset[1] ? word[31:16] : word[15:0];
always_comb begin
    case (funct3)
        3'b000: 
        data = {{24{b[7]}}, b};
        3'b001:
        data = {{16{h[15]}}, h};
        3'b010:
        data = word;
        3'b100: 
        data = {{24{1'b0}}, b};
        3'b101:
        data = {{16{1'b0}}, h};
        default:
        data = 32'b0;
    endcase
end
    
endmodule

`default_nettype wire
