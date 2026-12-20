module branch_unit (
    input logic [2:0] funct3,
    input logic z,
    input logic n,
    input logic c,
    input logic v,
    output logic taken
);

always_comb begin
  case (funct3)
    3'b000: taken = z; // beq
    3'b001: taken = ~z; // bne
    3'b100: taken = n ^ v; //blt
    3'b101: taken = ~(n ^ v); //bge 
    3'b110: taken = c;
    3'b111: taken = ~c;
    default: taken = '0;
  endcase
end
endmodule
