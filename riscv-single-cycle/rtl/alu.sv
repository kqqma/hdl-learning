module alu #(parameter WIDTH = 32) (
    input  [WIDTH-1:0] a, b,
    input  [3:0]       op,
    output reg [WIDTH-1:0] y,
    output reg         z, n, c, v
);
    always @(*) begin
        //defaults
        y = 0;
        {c, v} = 2'b00;

        case (op)
        4'b0000 : begin
            {c,y} = a + b; // add with carry
            v = (a[WIDTH-1] ~^ b[WIDTH-1]) & (a[WIDTH-1] ^ y[WIDTH-1]);
            end
        4'b1000 : begin
            {c,y} = a - b; // sub
            v = (a[WIDTH-1] ^ b[WIDTH-1]) & (a[WIDTH-1] ^ y[WIDTH-1]);
            end
        4'b0111 : y = a & b; // and
        4'b0110 : y = a | b; // or
        4'b0100 : y = a ^ b; // xor
        4'b0001 : y = a << b[4:0]; // shift left
        4'b0101 : y = a >> b[4:0]; // shift right logical
        4'b1101 : y = $signed(a) >>> b[4:0]; // shift right arithmetic
        4'b0010 : y = ($signed(a) < $signed(b)) ? 1 : 0; // signed less than
        4'b0011 : y = a < b ? 1 : 0; //unsigned less than
        default: y = 0; // default case
        endcase
        z = ~(|y);
        n = (y[WIDTH-1]);
    end
endmodule
