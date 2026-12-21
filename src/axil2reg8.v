`timescale 1ns/1ps
module axil2reg8 (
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
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [15:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [7:0]  s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,
    // Simple 8-bit register bus
    output wire        reg_we,
    output wire [7:0]  reg_addr,
    output wire [7:0]  reg_wdata,
    input  wire [7:0]  reg_rdata
);
wire wr_fire = s_axi_awvalid && s_axi_wvalid && !s_axi_bvalid;
assign s_axi_awready = !s_axi_bvalid;
assign s_axi_wready  = !s_axi_bvalid;
assign s_axi_bresp   = 2'b00;
assign s_axi_arready = !s_axi_rvalid;
assign s_axi_rresp   = 2'b00;

assign reg_we    = wr_fire && s_axi_wstrb;
assign reg_addr  = wr_fire ? s_axi_awaddr[7:0] : s_axi_araddr[7:0];
assign reg_wdata = s_axi_wdata;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        s_axi_bvalid <= 1'b0;
        s_axi_rvalid <= 1'b0;
        s_axi_rdata  <= 8'h00;
    end else begin
        if (wr_fire)
            s_axi_bvalid <= 1'b1;
        else if (s_axi_bvalid && s_axi_bready)
            s_axi_bvalid <= 1'b0;

        if (s_axi_arvalid && !s_axi_rvalid) begin
            s_axi_rdata  <= reg_rdata;
            s_axi_rvalid <= 1'b1;
        end else if (s_axi_rvalid && s_axi_rready) begin
            s_axi_rvalid <= 1'b0;
        end
    end
end
endmodule
