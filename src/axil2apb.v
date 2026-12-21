`timescale 1ns/1ps
module axil2apb (
    input  wire        clk,
    input  wire        rst_n,
    // AXI4-Lite Slave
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
    // APB Master (2 slots: 0=UART @0x9000, 1=GPIO @0x9100)
    output reg  [1:0]  psel,
    output reg         penable,
    output reg         pwrite,
    output reg  [3:0]  paddr,
    output reg  [7:0]  pwdata,
    input  wire [15:0] prdata,
    input  wire [1:0]  pready,
    input  wire [1:0]  pslverr
);
localparam APB_IDLE = 2'd0, APB_SETUP = 2'd1, APB_ACCESS = 2'd2;
reg [1:0] state;
reg       is_write;
reg       slot;

wire cur_ready  = slot ? pready[1]  : pready[0];
wire cur_slverr = slot ? pslverr[1] : pslverr[0];
wire [7:0] cur_rdata = slot ? prdata[15:8] : prdata[7:0];

reg [1:0] resp_reg;
assign s_axi_awready = (state == APB_IDLE) && !s_axi_bvalid && !s_axi_rvalid;
assign s_axi_wready  = (state == APB_IDLE) && !s_axi_bvalid && !s_axi_rvalid;
assign s_axi_arready = (state == APB_IDLE) && !s_axi_bvalid && !s_axi_rvalid && !(s_axi_awvalid && s_axi_wvalid);
assign s_axi_bresp   = resp_reg;
assign s_axi_rresp   = resp_reg;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state        <= APB_IDLE;
        psel         <= 2'b00;
        penable      <= 1'b0;
        pwrite       <= 1'b0;
        paddr        <= 4'h0;
        pwdata       <= 8'h00;
        is_write     <= 1'b0;
        slot         <= 1'b0;
        s_axi_bvalid <= 1'b0;
        s_axi_rvalid <= 1'b0;
        s_axi_rdata  <= 8'h00;
        resp_reg     <= 2'b00;
    end else begin
        if (s_axi_bvalid && s_axi_bready) s_axi_bvalid <= 1'b0;
        if (s_axi_rvalid && s_axi_rready) s_axi_rvalid <= 1'b0;

        case (state)
            APB_IDLE: begin
                psel    <= 2'b00;
                penable <= 1'b0;
                if (!s_axi_bvalid && !s_axi_rvalid) begin
                    if (s_axi_awvalid && s_axi_wvalid) begin
                        is_write <= 1'b1;
                        slot     <= s_axi_awaddr[8];
                        psel     <= s_axi_awaddr[8] ? 2'b10 : 2'b01;
                        pwrite   <= 1'b1;
                        paddr    <= s_axi_awaddr[3:0];
                        pwdata   <= s_axi_wdata;
                        state    <= APB_SETUP;
                    end else if (s_axi_arvalid) begin
                        is_write <= 1'b0;
                        slot     <= s_axi_araddr[8];
                        psel     <= s_axi_araddr[8] ? 2'b10 : 2'b01;
                        pwrite   <= 1'b0;
                        paddr    <= s_axi_araddr[3:0];
                        state    <= APB_SETUP;
                    end
                end
            end
            APB_SETUP: begin
                penable <= 1'b1;
                state   <= APB_ACCESS;
            end
            APB_ACCESS: begin
                if (cur_ready) begin
                    psel     <= 2'b00;
                    penable  <= 1'b0;
                    resp_reg <= cur_slverr ? 2'b10 : 2'b00;
                    if (is_write) begin
                        s_axi_bvalid <= 1'b1;
                    end else begin
                        s_axi_rdata  <= cur_rdata;
                        s_axi_rvalid <= 1'b1;
                    end
                    state <= APB_IDLE;
                end
            end
            default: state <= APB_IDLE;
        endcase
    end
end
endmodule
