`timescale 1ns/1ps
module gp_timer (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       we,
    input  wire [2:0] addr,
    input  wire [7:0] wdata,
    output reg  [7:0] rdata,
    input  wire       cap_in,
    output wire       pwm_out,
    output wire       irq
);
reg [7:0] ctrl;
reg [7:0] cnt;
reg [7:0] arr;
reg [7:0] ccr;
reg       uif;
reg       cif;
reg       cap_d;

assign pwm_out = ctrl[1] ? (cnt < ccr) : 1'b0;
assign irq     = ctrl[2] & (uif | cif);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ctrl  <= 8'h00;
        cnt   <= 8'h00;
        arr   <= 8'hFF;
        ccr   <= 8'h80;
        uif   <= 1'b0;
        cif   <= 1'b0;
        cap_d <= 1'b0;
    end else begin
        cap_d <= cap_in;
        if (cap_in && !cap_d && ctrl[0]) begin
            ccr <= cnt;
            cif <= 1'b1;
        end

        if (ctrl[0]) begin
            if (cnt >= arr) begin
                cnt <= 8'h00;
                uif <= 1'b1;
            end else begin
                cnt <= cnt + 8'd1;
            end
        end

        if (we) begin
            case (addr)
                3'h0: begin
                    ctrl <= wdata;
                    if (wdata[3]) begin
                        uif <= 1'b0;
                        cif <= 1'b0;
                    end
                end
                3'h1: cnt <= wdata;
                3'h2: arr <= wdata;
                3'h3: ccr <= wdata;
                3'h4: begin
                    if (wdata[0]) uif <= 1'b0;
                    if (wdata[1]) cif <= 1'b0;
                end
                default: ;
            endcase
        end
    end
end

always @(*) begin
    case (addr)
        3'h0:    rdata = ctrl;
        3'h1:    rdata = cnt;
        3'h2:    rdata = arr;
        3'h3:    rdata = ccr;
        3'h4:    rdata = {6'd0, cif, uif};
        default: rdata = 8'h00;
    endcase
end
endmodule
