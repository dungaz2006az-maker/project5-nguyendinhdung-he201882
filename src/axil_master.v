`timescale 1ns/1ps
module axil_master (
    input  wire        clk,
    input  wire        rst_n,
    // Simple CPU memory interface
    input  wire        req_valid,
    input  wire        req_we,
    input  wire [15:0] req_addr,
    input  wire [7:0]  req_wdata,
    output reg         req_ready,
    output reg  [7:0]  req_rdata,
    output reg         req_err,
    // AXI4-Lite Master interface
    output reg  [15:0] m_axi_awaddr,
    output reg         m_axi_awvalid,
    input  wire        m_axi_awready,
    output reg  [7:0]  m_axi_wdata,
    output reg         m_axi_wstrb,
    output reg         m_axi_wvalid,
    input  wire        m_axi_wready,
    input  wire [1:0]  m_axi_bresp,
    input  wire        m_axi_bvalid,
    output reg         m_axi_bready,
    output reg  [15:0] m_axi_araddr,
    output reg         m_axi_arvalid,
    input  wire        m_axi_arready,
    input  wire [7:0]  m_axi_rdata,
    input  wire [1:0]  m_axi_rresp,
    input  wire        m_axi_rvalid,
    output reg         m_axi_rready
);
localparam S_IDLE = 2'd0, S_WRITE = 2'd1, S_READ = 2'd2;
reg [1:0] state;
reg       aw_done, w_done;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state         <= S_IDLE;
        aw_done       <= 1'b0;
        w_done        <= 1'b0;
        req_ready     <= 1'b0;
        req_rdata     <= 8'h00;
        req_err       <= 1'b0;
        m_axi_awaddr  <= 16'h0000;
        m_axi_awvalid <= 1'b0;
        m_axi_wdata   <= 8'h00;
        m_axi_wstrb   <= 1'b0;
        m_axi_wvalid  <= 1'b0;
        m_axi_bready  <= 1'b0;
        m_axi_araddr  <= 16'h0000;
        m_axi_arvalid <= 1'b0;
        m_axi_rready  <= 1'b0;
    end else begin
        req_ready <= 1'b0;
        case (state)
            S_IDLE: begin
                if (req_valid && !req_ready) begin
                    req_err <= 1'b0;
                    if (req_we) begin
                        m_axi_awaddr  <= req_addr;
                        m_axi_awvalid <= 1'b1;
                        m_axi_wdata   <= req_wdata;
                        m_axi_wstrb   <= 1'b1;
                        m_axi_wvalid  <= 1'b1;
                        m_axi_bready  <= 1'b1;
                        aw_done       <= 1'b0;
                        w_done        <= 1'b0;
                        state         <= S_WRITE;
                    end else begin
                        m_axi_araddr  <= req_addr;
                        m_axi_arvalid <= 1'b1;
                        m_axi_rready  <= 1'b1;
                        state         <= S_READ;
                    end
                end
            end
            S_WRITE: begin
                if (m_axi_awvalid && m_axi_awready) begin
                    m_axi_awvalid <= 1'b0;
                    aw_done       <= 1'b1;
                end
                if (m_axi_wvalid && m_axi_wready) begin
                    m_axi_wvalid <= 1'b0;
                    w_done       <= 1'b1;
                end
                if (m_axi_bvalid && m_axi_bready) begin
                    m_axi_bready <= 1'b0;
                    req_err      <= (m_axi_bresp != 2'b00);
                    req_ready    <= 1'b1;
                    state        <= S_IDLE;
                end
            end
            S_READ: begin
                if (m_axi_arvalid && m_axi_arready) begin
                    m_axi_arvalid <= 1'b0;
                end
                if (m_axi_rvalid && m_axi_rready) begin
                    m_axi_rready <= 1'b0;
                    req_rdata    <= m_axi_rdata;
                    req_err      <= (m_axi_rresp != 2'b00);
                    req_ready    <= 1'b1;
                    state        <= S_IDLE;
                end
            end
            default: state <= S_IDLE;
        endcase
    end
end
endmodule
