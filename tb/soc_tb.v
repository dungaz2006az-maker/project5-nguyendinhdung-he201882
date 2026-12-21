`timescale 1ns/1ps
module soc_tb;
reg        clk;
reg        rst_n;
reg        uart_rx;
wire       uart_tx;
wire [7:0] gpio_out;
reg        cap_in;
wire       pwm_out;
wire       timer_irq;
wire       adc_cmp;
wire [7:0] adc_dac;
wire       adc_sample;
wire       bus_err;
wire       halted;

// 100 MHz clock (10 ns period)
initial clk = 1'b0;
always #5 clk = ~clk;

// Analog input model for SAR ADC (target value = 8'hA6 = 166)
localparam [7:0] ANALOG_VIN = 8'hA6;
assign adc_cmp = (ANALOG_VIN >= adc_dac);

// Instantiate SoC with fast UART baud for simulation (16 clks/bit)
risc8_soc_top #(.UART_CLKS_PER_BIT(16)) dut (
    .clk        (clk),
    .rst_n      (rst_n),
    .uart_rx    (uart_rx),
    .uart_tx    (uart_tx),
    .gpio_out   (gpio_out),
    .cap_in     (cap_in),
    .pwm_out    (pwm_out),
    .timer_irq  (timer_irq),
    .adc_cmp    (adc_cmp),
    .adc_dac    (adc_dac),
    .adc_sample (adc_sample),
    .bus_err    (bus_err),
    .halted     (halted)
);

// AXI4-Lite & APB Protocol Checker
integer proto_errors = 0;
reg [15:0] prev_awaddr, prev_araddr;
reg [7:0]  prev_wdata;
reg        prev_awvalid, prev_awready, prev_wvalid, prev_wready, prev_arvalid, prev_arready;

always @(posedge clk) begin
    if (!rst_n) begin
        prev_awvalid <= 1'b0; prev_awready <= 1'b0;
        prev_wvalid  <= 1'b0; prev_wready  <= 1'b0;
        prev_arvalid <= 1'b0; prev_arready <= 1'b0;
    end else begin
        // AXI4-Lite stability rules while VALID && !READY
        if (prev_awvalid && !prev_awready) begin
            if (!dut.m_awvalid || dut.m_awaddr !== prev_awaddr) begin
                $display("[PROTO ERR] AW channel violated stability at %0t", $time);
                proto_errors = proto_errors + 1;
            end
        end
        if (prev_wvalid && !prev_wready) begin
            if (!dut.m_wvalid || dut.m_wdata !== prev_wdata) begin
                $display("[PROTO ERR] W channel violated stability at %0t", $time);
                proto_errors = proto_errors + 1;
            end
        end
        if (prev_arvalid && !prev_arready) begin
            if (!dut.m_arvalid || dut.m_araddr !== prev_araddr) begin
                $display("[PROTO ERR] AR channel violated stability at %0t", $time);
                proto_errors = proto_errors + 1;
            end
        end
        // APB rule: PENABLE must only be asserted when PSEL != 0
        if (dut.penable && (dut.psel == 2'b00)) begin
            $display("[PROTO ERR] APB PENABLE high while PSEL==0 at %0t", $time);
            proto_errors = proto_errors + 1;
        end

        prev_awvalid <= dut.m_awvalid; prev_awready <= dut.m_awready; prev_awaddr <= dut.m_awaddr;
        prev_wvalid  <= dut.m_wvalid;  prev_wready  <= dut.m_wready;  prev_wdata  <= dut.m_wdata;
        prev_arvalid <= dut.m_arvalid; prev_arready <= dut.m_arready; prev_araddr <= dut.m_araddr;
    end
end

// UART TX Monitor (16 clks/bit = 160 ns/bit)
reg [7:0] uart_captured = 8'h00;
reg       uart_rx_ok    = 1'b0;
integer   b;
initial begin
    @(posedge rst_n);
    @(negedge uart_tx); // Start bit
    #240;               // Middle of bit 0 (1.5 * 160ns)
    for (b = 0; b < 8; b = b + 1) begin
        uart_captured[b] = uart_tx;
        #160;
    end
    if (uart_tx === 1'b1) uart_rx_ok = 1'b1; // Stop bit
end

// Track PWM and Timer IRQ activity
reg saw_pwm_high = 1'b0;
reg saw_irq_high = 1'b0;
always @(posedge clk) begin
    if (pwm_out)   saw_pwm_high <= 1'b1;
    if (timer_irq) saw_irq_high <= 1'b1;
end

integer fail_cnt = 0;
initial begin
    $dumpfile("sim/risc8_soc.vcd");
    $dumpvars(0, soc_tb);

    rst_n   = 1'b0;
    uart_rx = 1'b1;
    cap_in  = 1'b0;
    #40;
    rst_n   = 1'b1;

    // Wait for CPU halt or timeout
    begin : wait_loop
        integer t;
        for (t = 0; t < 2000; t = t + 1) begin
            @(posedge clk);
            if (halted) disable wait_loop;
        end
    end
    #2200; // Allow UART TX frame (10 bits * 160ns = 1600ns) to finish

    $display("==================================================");
    $display("       P5 RISC8 AXI4-Lite/APB SoC VERIFICATION    ");
    $display("==================================================");
    $display("Cycles: %0d | Stalls: %0d | Flushes: %0d",
             dut.u_cpu.cycle_cnt, dut.u_cpu.stall_cnt, dut.u_cpu.flush_cnt);

    if (!halted) begin
        $display("[FAIL] CPU did not halt within timeout");
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] CPU halted cleanly");

    if (dut.u_cpu.u_rf.r3 !== 8'h35) begin
        $display("[FAIL] Forwarding test R3 = 0x%02h (expected 0x35)", dut.u_cpu.u_rf.r3);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] Forwarding test R3 = 0x35");

    if (dut.u_cpu.u_rf.r5 !== 8'h45 || dut.u_cpu.stall_cnt == 0) begin
        $display("[FAIL] Load-Use hazard test R5 = 0x%02h, stalls=%0d", dut.u_cpu.u_rf.r5, dut.u_cpu.stall_cnt);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] Load-Use stall & RAM read/write R5 = 0x45");

    if (gpio_out !== 8'h5A) begin
        $display("[FAIL] APB GPIO out = 0x%02h (expected 0x5A)", gpio_out);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] APB GPIO out = 0x5A");

    if (!saw_pwm_high || !saw_irq_high) begin
        $display("[FAIL] GP Timer PWM=%b IRQ=%b", saw_pwm_high, saw_irq_high);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] GP Timer PWM & IRQ asserted");

    if (dut.u_cpu.u_rf.r2 !== ANALOG_VIN || dut.u_cpu.u_rf.r1 !== 8'h66) begin
        $display("[FAIL] SAR ADC result=0x%02h (exp 0x%02h), BCD_lo=0x%02h (exp 0x66)",
                 dut.u_cpu.u_rf.r2, ANALOG_VIN, dut.u_cpu.u_rf.r1);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] SAR ADC conversion = 0x%02h & BCD = 0x166", dut.u_cpu.u_rf.r2);

    if (!uart_rx_ok || uart_captured !== 8'h41) begin
        $display("[FAIL] APB UART TX captured = 0x%02h (expected 0x41 'A')", uart_captured);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] APB UART TX transmitted 'A' (0x41)");

    if (!bus_err) begin
        $display("[FAIL] Unmapped address SLVERR / bus_err not triggered");
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] Unmapped address 0xF000 triggered SLVERR & bus_err");

    if (proto_errors != 0) begin
        $display("[FAIL] Protocol checker detected %0d errors", proto_errors);
        fail_cnt = fail_cnt + 1;
    end else $display("[PASS] AXI4-Lite & APB Protocol Checker: 0 errors");

    $display("==================================================");
    if (fail_cnt == 0) $display("RESULT: ALL RTL TESTS PASSED!");
    else               $display("RESULT: %0d TEST(S) FAILED!", fail_cnt);
    $display("==================================================");
    $finish;
end
endmodule
