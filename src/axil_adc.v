`timescale 1ns/1ps
module axil_adc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [7:0]  s_axi_wdata,
    input  wire        s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [15:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [7:0]  s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    input  wire        adc_cmp,
    output wire [7:0]  adc_dac,
    output wire        adc_sample
);
wire        reg_we;
wire [7:0]  reg_addr;
wire [7:0]  reg_wdata;
wire [7:0]  adc_rdata, adc_raw_res;
wire [11:0] bcd_val;
reg  [7:0]  mux_rdata;

axil2reg8 u_bridge (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (s_axi_awaddr),
    .s_axi_awvalid (s_axi_awvalid),
    .s_axi_awready (s_axi_awready),
    .s_axi_wdata   (s_axi_wdata),
    .s_axi_wstrb   (s_axi_wstrb),
    .s_axi_wvalid  (s_axi_wvalid),
    .s_axi_wready  (s_axi_wready),
    .s_axi_bresp   (s_axi_bresp),
    .s_axi_bvalid  (s_axi_bvalid),
    .s_axi_bready  (s_axi_bready),
    .s_axi_araddr  (s_axi_araddr),
    .s_axi_arvalid (s_axi_arvalid),
    .s_axi_arready (s_axi_arready),
    .s_axi_rdata   (s_axi_rdata),
    .s_axi_rresp   (s_axi_rresp),
    .s_axi_rvalid  (s_axi_rvalid),
    .s_axi_rready  (s_axi_rready),
    .reg_we        (reg_we),
    .reg_addr      (reg_addr),
    .reg_wdata     (reg_wdata),
    .reg_rdata     (mux_rdata)
);

adc_periph u_adc (
    .clk        (clk),
    .rst_n      (rst_n),
    .we         (reg_we && !reg_addr[2]),
    .addr       (reg_addr[1:0]),
    .wdata      (reg_wdata),
    .rdata      (adc_rdata),
    .adc_cmp    (adc_cmp),
    .adc_dac    (adc_dac),
    .adc_sample (adc_sample),
    .raw_result (adc_raw_res)
);

adc_to_bcd u_bcd (
    .bin (adc_raw_res),
    .bcd (bcd_val)
);

always @(*) begin
    case (reg_addr[2:0])
        3'h4:    mux_rdata = bcd_val[7:0];
        3'h5:    mux_rdata = {4'd0, bcd_val[11:8]};
        default: mux_rdata = adc_rdata;
    endcase
end
endmodule
