`timescale 1ns/1ps
module adc_periph (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       we,
    input  wire [1:0] addr,
    input  wire [7:0] wdata,
    output reg  [7:0] rdata,
    input  wire       adc_cmp,
    output wire [7:0] adc_dac,
    output wire       adc_sample,
    output wire [7:0] raw_result
);
reg        start_pulse;
wire [7:0] result;
wire       eoc;
wire       busy;

adc_sar u_sar (
    .clk     (clk),
    .rst_n   (rst_n),
    .start   (start_pulse),
    .cmp     (adc_cmp),
    .dac_out (adc_dac),
    .sample  (adc_sample),
    .result  (result),
    .eoc     (eoc),
    .busy    (busy)
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        start_pulse <= 1'b0;
    end else begin
        start_pulse <= 1'b0;
        if (we && addr == 2'h0 && wdata[0]) begin
            start_pulse <= 1'b1;
        end
    end
end

always @(*) begin
    case (addr)
        2'h0:    rdata = 8'h00;
        2'h1:    rdata = {6'd0, busy, eoc};
        2'h2:    rdata = result;
        default: rdata = 8'h00;
    endcase
end
assign raw_result = result;
endmodule
