`timescale 1ns/1ps
module axil_interconnect (
    input  wire        clk,
    input  wire        rst_n,
    // Master port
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
    // 4 Slave ports (0: RAM, 1: Timer, 2: ADC, 3: APB Bridge)
    output wire [63:0] m_axi_awaddr,
    output wire [3:0]  m_axi_awvalid,
    input  wire [3:0]  m_axi_awready,
    output wire [31:0] m_axi_wdata,
    output wire [3:0]  m_axi_wstrb,
    output wire [3:0]  m_axi_wvalid,
    input  wire [3:0]  m_axi_wready,
    input  wire [7:0]  m_axi_bresp,
    input  wire [3:0]  m_axi_bvalid,
    output wire [3:0]  m_axi_bready,
    output wire [63:0] m_axi_araddr,
    output wire [3:0]  m_axi_arvalid,
    input  wire [3:0]  m_axi_arready,
    input  wire [31:0] m_axi_rdata,
    input  wire [7:0]  m_axi_rresp,
    input  wire [3:0]  m_axi_rvalid,
    output wire [3:0]  m_axi_rready
);
function [2:0] decode_addr;
    input [15:0] addr;
    begin
        if (addr[15:8] == 8'h00)      decode_addr = 3'd0; // RAM 0x0000-0x00FF
        else if (addr[15:8] == 8'h80) decode_addr = 3'd1; // Timer 0x8000-0x80FF
        else if (addr[15:8] == 8'h81) decode_addr = 3'd2; // ADC 0x8100-0x81FF
        else if (addr[15:12] == 4'h9) decode_addr = 3'd3; // APB 0x9000-0x9FFF
        else                          decode_addr = 3'd4; // Default SLVERR
    end
endfunction

wire [2:0] w_sel = decode_addr(s_axi_awaddr);
wire [2:0] r_sel = decode_addr(s_axi_araddr);

// Default SLVERR slave logic
reg def_bvalid, def_rvalid;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        def_bvalid <= 1'b0;
        def_rvalid <= 1'b0;
    end else begin
        if (w_sel == 3'd4 && s_axi_awvalid && s_axi_wvalid && !def_bvalid)
            def_bvalid <= 1'b1;
        else if (def_bvalid && s_axi_bready)
            def_bvalid <= 1'b0;

        if (r_sel == 3'd4 && s_axi_arvalid && !def_rvalid)
            def_rvalid <= 1'b1;
        else if (def_rvalid && s_axi_rready)
            def_rvalid <= 1'b0;
    end
end

assign m_axi_awaddr  = {4{s_axi_awaddr}};
assign m_axi_wdata   = {4{s_axi_wdata}};
assign m_axi_wstrb   = {4{s_axi_wstrb}};
assign m_axi_araddr  = {4{s_axi_araddr}};

assign m_axi_awvalid = {(w_sel==3'd3)&s_axi_awvalid, (w_sel==3'd2)&s_axi_awvalid, (w_sel==3'd1)&s_axi_awvalid, (w_sel==3'd0)&s_axi_awvalid};
assign m_axi_wvalid  = {(w_sel==3'd3)&s_axi_wvalid,  (w_sel==3'd2)&s_axi_wvalid,  (w_sel==3'd1)&s_axi_wvalid,  (w_sel==3'd0)&s_axi_wvalid};
assign m_axi_bready  = {(w_sel==3'd3)&s_axi_bready,  (w_sel==3'd2)&s_axi_bready,  (w_sel==3'd1)&s_axi_bready,  (w_sel==3'd0)&s_axi_bready};
assign m_axi_arvalid = {(r_sel==3'd3)&s_axi_arvalid, (r_sel==3'd2)&s_axi_arvalid, (r_sel==3'd1)&s_axi_arvalid, (r_sel==3'd0)&s_axi_arvalid};
assign m_axi_rready  = {(r_sel==3'd3)&s_axi_rready,  (r_sel==3'd2)&s_axi_rready,  (r_sel==3'd1)&s_axi_rready,  (r_sel==3'd0)&s_axi_rready};

assign s_axi_awready = (w_sel==3'd0) ? m_axi_awready[0] :
                       (w_sel==3'd1) ? m_axi_awready[1] :
                       (w_sel==3'd2) ? m_axi_awready[2] :
                       (w_sel==3'd3) ? m_axi_awready[3] : !def_bvalid;

assign s_axi_wready  = (w_sel==3'd0) ? m_axi_wready[0] :
                       (w_sel==3'd1) ? m_axi_wready[1] :
                       (w_sel==3'd2) ? m_axi_wready[2] :
                       (w_sel==3'd3) ? m_axi_wready[3] : !def_bvalid;

assign s_axi_bvalid  = (w_sel==3'd0) ? m_axi_bvalid[0] :
                       (w_sel==3'd1) ? m_axi_bvalid[1] :
                       (w_sel==3'd2) ? m_axi_bvalid[2] :
                       (w_sel==3'd3) ? m_axi_bvalid[3] : def_bvalid;

assign s_axi_bresp   = (w_sel==3'd0) ? m_axi_bresp[1:0] :
                       (w_sel==3'd1) ? m_axi_bresp[3:2] :
                       (w_sel==3'd2) ? m_axi_bresp[5:4] :
                       (w_sel==3'd3) ? m_axi_bresp[7:6] : 2'b10;

assign s_axi_arready = (r_sel==3'd0) ? m_axi_arready[0] :
                       (r_sel==3'd1) ? m_axi_arready[1] :
                       (r_sel==3'd2) ? m_axi_arready[2] :
                       (r_sel==3'd3) ? m_axi_arready[3] : !def_rvalid;

assign s_axi_rvalid  = (r_sel==3'd0) ? m_axi_rvalid[0] :
                       (r_sel==3'd1) ? m_axi_rvalid[1] :
                       (r_sel==3'd2) ? m_axi_rvalid[2] :
                       (r_sel==3'd3) ? m_axi_rvalid[3] : def_rvalid;

assign s_axi_rdata   = (r_sel==3'd0) ? m_axi_rdata[7:0]   :
                       (r_sel==3'd1) ? m_axi_rdata[15:8]  :
                       (r_sel==3'd2) ? m_axi_rdata[23:16] :
                       (r_sel==3'd3) ? m_axi_rdata[31:24] : 8'hEE;

assign s_axi_rresp   = (r_sel==3'd0) ? m_axi_rresp[1:0] :
                       (r_sel==3'd1) ? m_axi_rresp[3:2] :
                       (r_sel==3'd2) ? m_axi_rresp[5:4] :
                       (r_sel==3'd3) ? m_axi_rresp[7:6] : 2'b10;
endmodule
