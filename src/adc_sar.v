`timescale 1ns/1ps
module adc_sar (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire       cmp,
    output reg  [7:0] dac_out,
    output reg        sample,
    output reg  [7:0] result,
    output reg        eoc,
    output reg        busy
);
localparam S_IDLE = 2'd0, S_SAMPLE = 2'd1, S_CONV = 2'd2, S_DONE = 2'd3;
reg [1:0] state;
reg [2:0] bit_pos;
reg [7:0] sar_reg;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state   <= S_IDLE;
        bit_pos <= 3'd7;
        sar_reg <= 8'h00;
        dac_out <= 8'h00;
        sample  <= 1'b0;
        result  <= 8'h00;
        eoc     <= 1'b0;
        busy    <= 1'b0;
    end else begin
        case (state)
            S_IDLE: begin
                sample <= 1'b0;
                busy   <= 1'b0;
                if (start) begin
                    eoc     <= 1'b0;
                    busy    <= 1'b1;
                    sample  <= 1'b1;
                    bit_pos <= 3'd7;
                    sar_reg <= 8'h80;
                    dac_out <= 8'h80;
                    state   <= S_SAMPLE;
                end
            end
            S_SAMPLE: begin
                sample <= 1'b0;
                state  <= S_CONV;
            end
            S_CONV: begin
                if (cmp) begin
                    if (bit_pos == 3'd0) begin
                        result <= sar_reg;
                        state  <= S_DONE;
                    end else begin
                        sar_reg[bit_pos - 1] <= 1'b1;
                        dac_out <= sar_reg | (8'h01 << (bit_pos - 1));
                        bit_pos <= bit_pos - 3'd1;
                    end
                end else begin
                    if (bit_pos == 3'd0) begin
                        result <= sar_reg & ~8'h01;
                        state  <= S_DONE;
                    end else begin
                        sar_reg[bit_pos]     <= 1'b0;
                        sar_reg[bit_pos - 1] <= 1'b1;
                        dac_out <= (sar_reg & ~(8'h01 << bit_pos)) | (8'h01 << (bit_pos - 1));
                        bit_pos <= bit_pos - 3'd1;
                    end
                end
            end
            S_DONE: begin
                eoc   <= 1'b1;
                busy  <= 1'b0;
                state <= S_IDLE;
            end
        endcase
    end
end
endmodule
