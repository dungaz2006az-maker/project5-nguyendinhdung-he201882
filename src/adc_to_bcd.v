`timescale 1ns/1ps
module adc_to_bcd (
    input  wire [7:0]  bin,
    output reg  [11:0] bcd
);
integer i;
always @(*) begin
    bcd = 12'd0;
    for (i = 7; i >= 0; i = i - 1) begin
        if (bcd[3:0]   >= 4'd5) bcd[3:0]   = bcd[3:0]   + 4'd3;
        if (bcd[7:4]   >= 4'd5) bcd[7:4]   = bcd[7:4]   + 4'd3;
        if (bcd[11:8]  >= 4'd5) bcd[11:8]  = bcd[11:8]  + 4'd3;
        bcd = {bcd[10:0], bin[i]};
    end
end
endmodule
