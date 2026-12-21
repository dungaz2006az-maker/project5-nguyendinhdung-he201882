`timescale 1ns/1ps
module axil_ram (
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
    input  wire        s_axi_rready
);
reg [7:0] mem [0:255];
integer i;

assign s_axi_awready = !s_axi_bvalid;
assign s_axi_wready  = !s_axi_bvalid;
assign s_axi_bresp   = 2'b00;
assign s_axi_arready = !s_axi_rvalid;
assign s_axi_rresp   = 2'b00;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        s_axi_bvalid <= 1'b0;
        s_axi_rvalid <= 1'b0;
        s_axi_rdata  <= 8'h00;
        for (i = 0; i < 256; i = i + 1) mem[i] <= 8'h00;
    end else begin
        if (s_axi_awvalid && s_axi_wvalid && !s_axi_bvalid) begin
            if (s_axi_wstrb) mem[s_axi_awaddr[7:0]] <= s_axi_wdata;
            s_axi_bvalid <= 1'b1;
        end else if (s_axi_bvalid && s_axi_bready) begin
            s_axi_bvalid <= 1'b0;
        end

        if (s_axi_arvalid && !s_axi_rvalid) begin
            s_axi_rdata  <= mem[s_axi_araddr[7:0]];
            s_axi_rvalid <= 1'b1;
        end else if (s_axi_rvalid && s_axi_rready) begin
            s_axi_rvalid <= 1'b0;
        end
    end
end
endmodule
