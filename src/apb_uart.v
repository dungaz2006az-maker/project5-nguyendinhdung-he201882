`timescale 1ns/1ps
module apb_uart #(
    parameter CLKS_PER_BIT = 1736
)(
    input  wire       pclk,
    input  wire       presetn,
    input  wire       psel,
    input  wire       penable,
    input  wire       pwrite,
    input  wire [3:0] paddr,
    input  wire [7:0] pwdata,
    output reg  [7:0] prdata,
    output wire       pready,
    output wire       pslverr,
    input  wire       uart_rx,
    output wire       uart_tx
);
assign pready  = 1'b1;
assign pslverr = 1'b0;

reg        tx_start;
reg  [7:0] tx_data;
wire       tx_busy;

wire [7:0] rx_data;
wire       rx_done;
reg  [7:0] rx_buf;
reg        rx_valid;

uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
    .clk   (pclk),
    .rst_n (presetn),
    .start (tx_start),
    .data  (tx_data),
    .tx    (uart_tx),
    .busy  (tx_busy)
);

uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
    .clk   (pclk),
    .rst_n (presetn),
    .rx    (uart_rx),
    .data  (rx_data),
    .done  (rx_done)
);

always @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
        tx_start <= 1'b0;
        tx_data  <= 8'h00;
        rx_buf   <= 8'h00;
        rx_valid <= 1'b0;
    end else begin
        tx_start <= 1'b0;
        if (rx_done) begin
            rx_buf   <= rx_data;
            rx_valid <= 1'b1;
        end
        if (psel && penable) begin
            if (pwrite && paddr[3:0] == 4'h0) begin
                tx_data  <= pwdata;
                tx_start <= 1'b1;
            end else if (!pwrite && paddr[3:0] == 4'h4) begin
                rx_valid <= 1'b0;
            end
        end
    end
end

always @(*) begin
    case (paddr[3:0])
        4'h0:    prdata = tx_data;
        4'h4:    prdata = rx_buf;
        4'h8:    prdata = {6'd0, rx_valid, tx_busy};
        default: prdata = 8'h00;
    endcase
end
endmodule
