`timescale 1ns/1ps
module prog_rom (
    input  wire [7:0]  addr,
    output reg  [15:0] data
);
// Encoding:
// [15:12] OP: 0=NOP, 1=ADD, 2=SUB, 3=AND, 4=OR, 5=XOR, 6=SHL, 7=SHR,
//             8=LDI(rd,imm8), 9=ADDI(rd,imm4), A=LDB(rd,imm4 @ {R6,R7}+imm4),
//             B=STB(rs,imm4 @ {R6,R7}+imm4), C=BEQ(ra,rb,off4), D=JMP(imm8), F=HLT
function [15:0] ins_r;
    input [3:0] op; input [2:0] rd, ra, rb;
    ins_r = {op, rd, ra, rb, 3'b000};
endfunction

function [15:0] ins_i8;
    input [3:0] op; input [2:0] rd; input [7:0] imm8;
    ins_i8 = {op, rd, 1'b0, imm8};
endfunction

function [15:0] ins_i4;
    input [3:0] op; input [2:0] rd, ra; input [3:0] imm4;
    ins_i4 = {op, rd, ra, 2'b00, imm4};
endfunction

always @(*) begin
    case (addr)
        // 1. ALU & Forwarding test
        8'd0:  data = ins_i8(4'h8, 3'd1, 8'h10);          // LDI R1, 0x10
        8'd1:  data = ins_i8(4'h8, 3'd2, 8'h25);          // LDI R2, 0x25
        8'd2:  data = ins_r (4'h1, 3'd3, 3'd1, 3'd2);     // ADD R3, R1, R2 -> 0x35 (EX->EX fwd)

        // 2. AXI4-Lite RAM Write & Read (0x0010) + Load-Use Stall test
        8'd3:  data = ins_i8(4'h8, 3'd6, 8'h00);          // LDI R6, 0x00
        8'd4:  data = ins_i8(4'h8, 3'd7, 8'h10);          // LDI R7, 0x10
        8'd5:  data = ins_i4(4'hB, 3'd3, 3'd0, 4'h0);     // STB R3, [0x0010] (writes 0x35)
        8'd6:  data = ins_i4(4'hA, 3'd4, 3'd0, 4'h0);     // LDB R4, [0x0010] (reads 0x35)
        8'd7:  data = ins_r (4'h1, 3'd5, 3'd4, 3'd1);     // ADD R5, R4, R1 -> 0x45 (triggers Load-Use stall)

        // 3. APB GPIO Write (0x9100 <- 0x5A)
        8'd8:  data = ins_i8(4'h8, 3'd6, 8'h91);          // LDI R6, 0x91
        8'd9:  data = ins_i8(4'h8, 3'd7, 8'h00);          // LDI R7, 0x00
        8'd10: data = ins_i8(4'h8, 3'd1, 8'h5A);          // LDI R1, 0x5A
        8'd11: data = ins_i4(4'hB, 3'd1, 3'd0, 4'h0);     // STB R1, [0x9100] -> gpio_out = 0x5A

        // 4. GP Timer + PWM Setup (0x8000: ARR=10, CCR=5, CTRL=0x07 EN+PWM+IRQ)
        8'd12: data = ins_i8(4'h8, 3'd6, 8'h80);          // LDI R6, 0x80
        8'd13: data = ins_i8(4'h8, 3'd7, 8'h00);          // LDI R7, 0x00
        8'd14: data = ins_i8(4'h8, 3'd1, 8'd10);          // LDI R1, 10
        8'd15: data = ins_i4(4'hB, 3'd1, 3'd0, 4'h2);     // STB R1, [0x8002] (ARR=10)
        8'd16: data = ins_i8(4'h8, 3'd1, 8'd5);           // LDI R1, 5
        8'd17: data = ins_i4(4'hB, 3'd1, 3'd0, 4'h3);     // STB R1, [0x8003] (CCR=5)
        8'd18: data = ins_i8(4'h8, 3'd1, 8'h07);          // LDI R1, 0x07 (EN|PWM|IRQ)
        8'd19: data = ins_i4(4'hB, 3'd1, 3'd0, 4'h0);     // STB R1, [0x8000] (CTRL)

        // 5. SAR ADC Start & Read (0x8100 <- 1, wait 10 cycles, read DATA @0x8102 & BCD @0x8104)
        8'd20: data = ins_i8(4'h8, 3'd6, 8'h81);          // LDI R6, 0x81
        8'd21: data = ins_i8(4'h8, 3'd1, 8'h01);          // LDI R1, 0x01
        8'd22: data = ins_i4(4'hB, 3'd1, 3'd0, 4'h0);     // STB R1, [0x8100] (START ADC)
        8'd23: data = 16'h0000;                           // NOPs waiting 10 cycles for SAR conversion
        8'd24: data = 16'h0000;
        8'd25: data = 16'h0000;
        8'd26: data = 16'h0000;
        8'd27: data = 16'h0000;
        8'd28: data = 16'h0000;
        8'd29: data = 16'h0000;
        8'd30: data = 16'h0000;
        8'd31: data = ins_i4(4'hA, 3'd2, 3'd0, 4'h2);     // LDB R2, [0x8102] (ADC result -> 0xA6)
        8'd32: data = ins_i4(4'hA, 3'd1, 3'd0, 4'h4);     // LDB R1, [0x8104] (BCD low -> 0x66)

        // 6. APB UART Transmit 'A' (0x9000 <- 0x41)
        8'd33: data = ins_i8(4'h8, 3'd6, 8'h90);          // LDI R6, 0x90
        8'd34: data = ins_i8(4'h8, 3'd7, 8'h00);          // LDI R7, 0x00 (restore addr low=0x00, keep BCD in R1 via ADD)
        8'd35: data = ins_i8(4'h8, 3'd4, 8'h41);          // LDI R4, 'A' (0x41)
        8'd36: data = ins_i4(4'hB, 3'd4, 3'd0, 4'h0);     // STB R4, [0x9000] -> UART TX 'A'

        // 7. Unmapped address access to verify SLVERR / bus_err (0xF000)
        8'd37: data = ins_i8(4'h8, 3'd6, 8'hF0);          // LDI R6, 0xF0
        8'd38: data = ins_i4(4'hA, 3'd4, 3'd0, 4'h0);     // LDB R4, [0xF000] -> triggers bus_err

        // 8. Halt CPU
        8'd39: data = 16'hF000;                           // HLT
        default: data = 16'hF000;
    endcase
end
endmodule
