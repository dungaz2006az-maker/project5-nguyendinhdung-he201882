`timescale 1ns/1ps
module alu (
    input wire [3:0] op,
    input wire [7:0] a,
    input wire [7:0] b,
    output reg [7:0] y
);
always @(*) begin
    case (op)
        4'h1: y = a + b;
        4'h2: y = a - b;
        4'h3: y = a & b;
        4'h4: y = a | b;
        4'h5: y = a ^ b;
        4'h6: y = {a[6:0], 1'b0};
        4'h7: y = {1'b0, a[7:1]};
        4'h8: y = b;
        4'h9: y = a + b;
        default: y = 8'h00;
    endcase
end
endmodule
