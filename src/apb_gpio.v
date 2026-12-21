`timescale 1ns/1ps
module apb_gpio (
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
    output reg  [7:0] gpio_out
);
assign pready  = 1'b1;
assign pslverr = 1'b0;

always @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
        gpio_out <= 8'h00;
    end else if (psel && penable && pwrite) begin
        case (paddr[3:0])
            4'h0: gpio_out <= pwdata;
            4'h4: gpio_out <= gpio_out | pwdata;
            4'h8: gpio_out <= gpio_out & ~pwdata;
            default: ;
        endcase
    end
end

always @(*) begin
    case (paddr[3:0])
        4'h0, 4'h4, 4'h8: prdata = gpio_out;
        default:          prdata = 8'h00;
    endcase
end
endmodule
