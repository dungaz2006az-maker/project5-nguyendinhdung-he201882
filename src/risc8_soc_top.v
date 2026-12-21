`timescale 1ns/1ps
module risc8_soc_top #(
    parameter UART_CLKS_PER_BIT = 1736
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [7:0] gpio_out,
    input  wire       cap_in,
    output wire       pwm_out,
    output wire       timer_irq,
    input  wire       adc_cmp,
    output wire [7:0] adc_dac,
    output wire       adc_sample,
    output wire       bus_err,
    output wire       halted
);
// Instruction ROM wires
wire [7:0]  imem_addr;
wire [15:0] imem_data;

// CPU <-> AXI4-Lite Master wires
wire        req_valid, req_we, req_ready, req_err;
wire [15:0] req_addr;
wire [7:0]  req_wdata, req_rdata;

// AXI4-Lite Master <-> Interconnect wires
wire [15:0] m_awaddr, m_araddr;
wire        m_awvalid, m_awready, m_wstrb, m_wvalid, m_wready;
wire        m_bvalid, m_bready, m_arvalid, m_arready, m_rvalid, m_rready;
wire [7:0]  m_wdata, m_rdata;
wire [1:0]  m_bresp, m_rresp;

// Interconnect <-> 4 Slaves packed wires
wire [63:0] s_awaddr, s_araddr;
wire [3:0]  s_awvalid, s_awready, s_wstrb, s_wvalid, s_wready;
wire [3:0]  s_bvalid, s_bready, s_arvalid, s_arready, s_rvalid, s_rready;
wire [31:0] s_wdata, s_rdata;
wire [7:0]  s_bresp, s_rresp;

// APB Bridge <-> APB Peripherals wires
wire [1:0]  psel, pready, pslverr;
wire        penable, pwrite;
wire [3:0]  paddr;
wire [7:0]  pwdata;
wire [15:0] prdata;

prog_rom u_rom (
    .addr (imem_addr),
    .data (imem_data)
);

risc8_pipe u_cpu (
    .clk       (clk),
    .rst_n     (rst_n),
    .imem_addr (imem_addr),
    .imem_data (imem_data),
    .mem_valid (req_valid),
    .mem_we    (req_we),
    .mem_addr  (req_addr),
    .mem_wdata (req_wdata),
    .mem_ready (req_ready),
    .mem_rdata (req_rdata),
    .mem_err   (req_err),
    .bus_err   (bus_err),
    .halted    (halted),
    .cycle_cnt (),
    .stall_cnt (),
    .flush_cnt ()
);

axil_master u_axil_m (
    .clk           (clk),
    .rst_n         (rst_n),
    .req_valid     (req_valid),
    .req_we        (req_we),
    .req_addr      (req_addr),
    .req_wdata     (req_wdata),
    .req_ready     (req_ready),
    .req_rdata     (req_rdata),
    .req_err       (req_err),
    .m_axi_awaddr  (m_awaddr),
    .m_axi_awvalid (m_awvalid),
    .m_axi_awready (m_awready),
    .m_axi_wdata   (m_wdata),
    .m_axi_wstrb   (m_wstrb),
    .m_axi_wvalid  (m_wvalid),
    .m_axi_wready  (m_wready),
    .m_axi_bresp   (m_bresp),
    .m_axi_bvalid  (m_bvalid),
    .m_axi_bready  (m_bready),
    .m_axi_araddr  (m_araddr),
    .m_axi_arvalid (m_arvalid),
    .m_axi_arready (m_arready),
    .m_axi_rdata   (m_rdata),
    .m_axi_rresp   (m_rresp),
    .m_axi_rvalid  (m_rvalid),
    .m_axi_rready  (m_rready)
);

axil_interconnect u_ic (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (m_awaddr),
    .s_axi_awvalid (m_awvalid),
    .s_axi_awready (m_awready),
    .s_axi_wdata   (m_wdata),
    .s_axi_wstrb   (m_wstrb),
    .s_axi_wvalid  (m_wvalid),
    .s_axi_wready  (m_wready),
    .s_axi_bresp   (m_bresp),
    .s_axi_bvalid  (m_bvalid),
    .s_axi_bready  (m_bready),
    .s_axi_araddr  (m_araddr),
    .s_axi_arvalid (m_arvalid),
    .s_axi_arready (m_arready),
    .s_axi_rdata   (m_rdata),
    .s_axi_rresp   (m_rresp),
    .s_axi_rvalid  (m_rvalid),
    .s_axi_rready  (m_rready),
    .m_axi_awaddr  (s_awaddr),
    .m_axi_awvalid (s_awvalid),
    .m_axi_awready (s_awready),
    .m_axi_wdata   (s_wdata),
    .m_axi_wstrb   (s_wstrb),
    .m_axi_wvalid  (s_wvalid),
    .m_axi_wready  (s_wready),
    .m_axi_bresp   (s_bresp),
    .m_axi_bvalid  (s_bvalid),
    .m_axi_bready  (s_bready),
    .m_axi_araddr  (s_araddr),
    .m_axi_arvalid (s_arvalid),
    .m_axi_arready (s_arready),
    .m_axi_rdata   (s_rdata),
    .m_axi_rresp   (s_rresp),
    .m_axi_rvalid  (s_rvalid),
    .m_axi_rready  (s_rready)
);

// Slave 0: AXI4-Lite RAM (0x0000 - 0x00FF)
axil_ram u_ram (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (s_awaddr[15:0]),
    .s_axi_awvalid (s_awvalid[0]),
    .s_axi_awready (s_awready[0]),
    .s_axi_wdata   (s_wdata[7:0]),
    .s_axi_wstrb   (s_wstrb[0]),
    .s_axi_wvalid  (s_wvalid[0]),
    .s_axi_wready  (s_wready[0]),
    .s_axi_bresp   (s_bresp[1:0]),
    .s_axi_bvalid  (s_bvalid[0]),
    .s_axi_bready  (s_bready[0]),
    .s_axi_araddr  (s_araddr[15:0]),
    .s_axi_arvalid (s_arvalid[0]),
    .s_axi_arready (s_arready[0]),
    .s_axi_rdata   (s_rdata[7:0]),
    .s_axi_rresp   (s_rresp[1:0]),
    .s_axi_rvalid  (s_rvalid[0]),
    .s_axi_rready  (s_rready[0])
);

// Slave 1: AXI4-Lite GP Timer (0x8000 - 0x80FF)
axil_timer u_timer (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (s_awaddr[31:16]),
    .s_axi_awvalid (s_awvalid[1]),
    .s_axi_awready (s_awready[1]),
    .s_axi_wdata   (s_wdata[15:8]),
    .s_axi_wstrb   (s_wstrb[1]),
    .s_axi_wvalid  (s_wvalid[1]),
    .s_axi_wready  (s_wready[1]),
    .s_axi_bresp   (s_bresp[3:2]),
    .s_axi_bvalid  (s_bvalid[1]),
    .s_axi_bready  (s_bready[1]),
    .s_axi_araddr  (s_araddr[31:16]),
    .s_axi_arvalid (s_arvalid[1]),
    .s_axi_arready (s_arready[1]),
    .s_axi_rdata   (s_rdata[15:8]),
    .s_axi_rresp   (s_rresp[3:2]),
    .s_axi_rvalid  (s_rvalid[1]),
    .s_axi_rready  (s_rready[1]),
    .cap_in        (cap_in),
    .pwm_out       (pwm_out),
    .timer_irq     (timer_irq)
);

// Slave 2: AXI4-Lite SAR ADC (0x8100 - 0x81FF)
axil_adc u_adc (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (s_awaddr[47:32]),
    .s_axi_awvalid (s_awvalid[2]),
    .s_axi_awready (s_awready[2]),
    .s_axi_wdata   (s_wdata[23:16]),
    .s_axi_wstrb   (s_wstrb[2]),
    .s_axi_wvalid  (s_wvalid[2]),
    .s_axi_wready  (s_wready[2]),
    .s_axi_bresp   (s_bresp[5:4]),
    .s_axi_bvalid  (s_bvalid[2]),
    .s_axi_bready  (s_bready[2]),
    .s_axi_araddr  (s_araddr[47:32]),
    .s_axi_arvalid (s_arvalid[2]),
    .s_axi_arready (s_arready[2]),
    .s_axi_rdata   (s_rdata[23:16]),
    .s_axi_rresp   (s_rresp[5:4]),
    .s_axi_rvalid  (s_rvalid[2]),
    .s_axi_rready  (s_rready[2]),
    .adc_cmp       (adc_cmp),
    .adc_dac       (adc_dac),
    .adc_sample    (adc_sample)
);

// Slave 3: AXI4-Lite to APB Bridge (0x9000 - 0x9FFF)
axil2apb u_apb_bridge (
    .clk           (clk),
    .rst_n         (rst_n),
    .s_axi_awaddr  (s_awaddr[63:48]),
    .s_axi_awvalid (s_awvalid[3]),
    .s_axi_awready (s_awready[3]),
    .s_axi_wdata   (s_wdata[31:24]),
    .s_axi_wstrb   (s_wstrb[3]),
    .s_axi_wvalid  (s_wvalid[3]),
    .s_axi_wready  (s_wready[3]),
    .s_axi_bresp   (s_bresp[7:6]),
    .s_axi_bvalid  (s_bvalid[3]),
    .s_axi_bready  (s_bready[3]),
    .s_axi_araddr  (s_araddr[63:48]),
    .s_axi_arvalid (s_arvalid[3]),
    .s_axi_arready (s_arready[3]),
    .s_axi_rdata   (s_rdata[31:24]),
    .s_axi_rresp   (s_rresp[7:6]),
    .s_axi_rvalid  (s_rvalid[3]),
    .s_axi_rready  (s_rready[3]),
    .psel          (psel),
    .penable       (penable),
    .pwrite        (pwrite),
    .paddr         (paddr),
    .pwdata        (pwdata),
    .prdata        (prdata),
    .pready        (pready),
    .pslverr       (pslverr)
);

// APB Slot 0: UART (0x9000)
apb_uart #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) u_uart (
    .pclk    (clk),
    .presetn (rst_n),
    .psel    (psel[0]),
    .penable (penable),
    .pwrite  (pwrite),
    .paddr   (paddr),
    .pwdata  (pwdata),
    .prdata  (prdata[7:0]),
    .pready  (pready[0]),
    .pslverr (pslverr[0]),
    .uart_rx (uart_rx),
    .uart_tx (uart_tx)
);

// APB Slot 1: GPIO (0x9100)
apb_gpio u_gpio (
    .pclk    (clk),
    .presetn (rst_n),
    .psel    (psel[1]),
    .penable (penable),
    .pwrite  (pwrite),
    .paddr   (paddr),
    .pwdata  (pwdata),
    .prdata  (prdata[15:8]),
    .pready  (pready[1]),
    .pslverr (pslverr[1]),
    .gpio_out(gpio_out)
);
endmodule
