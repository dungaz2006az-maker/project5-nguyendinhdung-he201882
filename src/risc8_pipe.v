`timescale 1ns/1ps
module risc8_pipe (
    input  wire        clk,
    input  wire        rst_n,
    // Instruction ROM interface
    output wire [7:0]  imem_addr,
    input  wire [15:0] imem_data,
    // Data Memory / Bus interface
    output wire        mem_valid,
    output wire        mem_we,
    output wire [15:0] mem_addr,
    output wire [7:0]  mem_wdata,
    input  wire        mem_ready,
    input  wire [7:0]  mem_rdata,
    input  wire        mem_err,
    // Status flags
    output reg         bus_err,
    output reg         halted,
    output reg  [15:0] cycle_cnt,
    output reg  [15:0] stall_cnt,
    output reg  [15:0] flush_cnt
);
// Opcodes [15:12]
localparam OP_NOP  = 4'h0,
           OP_ADD  = 4'h1,
           OP_SUB  = 4'h2,
           OP_AND  = 4'h3,
           OP_OR   = 4'h4,
           OP_XOR  = 4'h5,
           OP_SHL  = 4'h6,
           OP_SHR  = 4'h7,
           OP_LDI  = 4'h8,
           OP_ADDI = 4'h9,
           OP_LDB  = 4'hA,
           OP_STB  = 4'hB,
           OP_BEQ  = 4'hC,
           OP_JMP  = 4'hD,
           OP_HLT  = 4'hF;

// IF stage
reg  [7:0] pc;
assign imem_addr = pc;

// IF/ID pipeline register
reg [15:0] if_id_ir;
reg [7:0]  if_id_pc;

// ID stage decode
wire [3:0] id_op   = if_id_ir[15:12];
wire [2:0] id_rd   = if_id_ir[11:9];
wire [2:0] id_ra   = if_id_ir[8:6];
wire [2:0] id_rb   = if_id_ir[5:3];
wire [7:0] id_imm8 = if_id_ir[7:0];
wire [3:0] id_imm4 = if_id_ir[3:0];

wire [2:0] rf_raddr_a = (id_op == OP_ADDI) ? id_rd :
                        (id_op == OP_LDB || id_op == OP_STB) ? 3'd6 : id_ra;
wire [2:0] rf_raddr_b = (id_op == OP_STB)  ? id_rd :
                        (id_op == OP_LDB)  ? 3'd7 : id_rb;
wire [7:0] rf_rdata_a, rf_rdata_b, rf_r7_val;

// WB stage signals (declared early for regfile)
reg        mem_wb_reg_we;
reg  [2:0] mem_wb_rd;
reg  [7:0] mem_wb_wdata;

regfile u_rf (
    .clk     (clk),
    .rst_n   (rst_n),
    .we      (mem_wb_reg_we && !bus_stall && !halted),
    .waddr   (mem_wb_rd),
    .wdata   (mem_wb_wdata),
    .raddr_a (rf_raddr_a),
    .rdata_a (rf_rdata_a),
    .raddr_b (rf_raddr_b),
    .rdata_b (rf_rdata_b),
    .r7_out  (rf_r7_val)
);

// ID/EX pipeline register
reg [3:0]  id_ex_op;
reg [2:0]  id_ex_rd;
reg [2:0]  id_ex_ra;
reg [2:0]  id_ex_rb;
reg [7:0]  id_ex_val_a;
reg [7:0]  id_ex_val_b;
reg [7:0]  id_ex_r7;
reg [7:0]  id_ex_imm8;
reg [3:0]  id_ex_imm4;
reg [7:0]  id_ex_pc;
reg        id_ex_reg_we;
reg        id_ex_mem_read;
reg        id_ex_mem_write;
reg        id_ex_halt;

// EX/MEM pipeline register
reg [3:0]  ex_mem_op;
reg [2:0]  ex_mem_rd;
reg [7:0]  ex_mem_alu_y;
reg [15:0] ex_mem_addr16;
reg [7:0]  ex_mem_wdata;
reg        ex_mem_reg_we;
reg        ex_mem_mem_read;
reg        ex_mem_mem_write;
reg        ex_mem_halt;

// Forwarding logic for EX stage
wire [7:0] ex_fwd_a = (ex_mem_reg_we && ex_mem_rd != 3'd0 && ex_mem_rd == id_ex_ra) ? ex_mem_alu_y :
                      (mem_wb_reg_we && mem_wb_rd != 3'd0 && mem_wb_rd == id_ex_ra) ? mem_wb_wdata : id_ex_val_a;

wire [7:0] ex_fwd_b = (ex_mem_reg_we && ex_mem_rd != 3'd0 && ex_mem_rd == id_ex_rb) ? ex_mem_alu_y :
                      (mem_wb_reg_we && mem_wb_rd != 3'd0 && mem_wb_rd == id_ex_rb) ? mem_wb_wdata : id_ex_val_b;

// Also forward R7 for 16-bit pointer low byte in LDB/STB
wire [7:0] ex_ptr_hi = ex_fwd_a;
wire [7:0] ex_ptr_lo = (ex_mem_reg_we && ex_mem_rd == 3'd7) ? ex_mem_alu_y :
                       (mem_wb_reg_we && mem_wb_rd == 3'd7) ? mem_wb_wdata : id_ex_r7;

wire [3:0] alu_op = (id_ex_op >= OP_ADD && id_ex_op <= OP_ADDI) ? id_ex_op : 4'h1;
wire [7:0] alu_b  = (id_ex_op == OP_LDI)  ? id_ex_imm8 :
                    (id_ex_op == OP_ADDI) ? {{4{id_ex_imm4[3]}}, id_ex_imm4} : ex_fwd_b;
wire [7:0] alu_y;

alu u_alu (
    .op (alu_op),
    .a  (ex_fwd_a),
    .b  (alu_b),
    .y  (alu_y)
);

// Branch decision in EX
wire       take_branch = (id_ex_op == OP_JMP) ||
                         (id_ex_op == OP_BEQ && (ex_fwd_a == ex_fwd_b));
wire [7:0] branch_target = (id_ex_op == OP_JMP) ? id_ex_imm8 :
                           (id_ex_pc + {{4{id_ex_imm4[3]}}, id_ex_imm4});

// Load-use hazard detection
wire load_use_hazard = id_ex_mem_read && (id_ex_rd != 3'd0) &&
                       ((id_ex_rd == rf_raddr_a) || (id_ex_rd == rf_raddr_b) ||
                        ((id_op == OP_LDB || id_op == OP_STB) && (id_ex_rd == 3'd6 || id_ex_rd == 3'd7)));

// Bus interface & bus_stall
reg bus_req_active;
assign mem_valid = (ex_mem_mem_read || ex_mem_mem_write) && !bus_req_active;
assign mem_we    = ex_mem_mem_write;
assign mem_addr  = ex_mem_addr16;
assign mem_wdata = ex_mem_wdata;

wire bus_busy  = (ex_mem_mem_read || ex_mem_mem_write) && !mem_ready;
wire bus_stall = bus_busy;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        bus_req_active <= 1'b0;
    end else begin
        if (mem_valid)
            bus_req_active <= 1'b1;
        else if (mem_ready)
            bus_req_active <= 1'b0;
    end
end

// ID control decode helper
wire id_writes_reg = (id_op >= OP_ADD && id_op <= OP_LDB) && (id_rd != 3'd0);
wire id_reads_mem  = (id_op == OP_LDB);
wire id_writes_mem = (id_op == OP_STB);
wire id_is_halt    = (id_op == OP_HLT);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pc               <= 8'd0;
        if_id_ir         <= 16'h0000;
        if_id_pc         <= 8'd0;
        id_ex_op         <= OP_NOP;
        id_ex_rd         <= 3'd0;
        id_ex_ra         <= 3'd0;
        id_ex_rb         <= 3'd0;
        id_ex_val_a      <= 8'd0;
        id_ex_val_b      <= 8'd0;
        id_ex_imm8       <= 8'd0;
        id_ex_imm4       <= 4'd0;
        id_ex_pc         <= 8'd0;
        id_ex_reg_we     <= 1'b0;
        id_ex_mem_read   <= 1'b0;
        id_ex_mem_write  <= 1'b0;
        id_ex_halt       <= 1'b0;
        ex_mem_op        <= OP_NOP;
        ex_mem_rd        <= 3'd0;
        ex_mem_alu_y     <= 8'd0;
        ex_mem_addr16    <= 16'd0;
        ex_mem_wdata     <= 8'd0;
        ex_mem_reg_we    <= 1'b0;
        ex_mem_mem_read  <= 1'b0;
        ex_mem_mem_write <= 1'b0;
        ex_mem_halt      <= 1'b0;
        mem_wb_reg_we    <= 1'b0;
        mem_wb_rd        <= 3'd0;
        mem_wb_wdata     <= 8'd0;
        bus_err          <= 1'b0;
        halted           <= 1'b0;
        cycle_cnt        <= 16'd0;
        stall_cnt        <= 16'd0;
        flush_cnt        <= 16'd0;
    end else if (!halted) begin
        cycle_cnt <= cycle_cnt + 16'd1;
        if (bus_stall || load_use_hazard) stall_cnt <= stall_cnt + 16'd1;
        if (take_branch && !bus_stall)    flush_cnt <= flush_cnt + 16'd1;

        if (!bus_stall) begin
            if ((ex_mem_mem_read || ex_mem_mem_write) && mem_ready && mem_err)
                bus_err <= 1'b1;

            // MEM -> WB
            mem_wb_reg_we <= ex_mem_reg_we;
            mem_wb_rd     <= ex_mem_rd;
            mem_wb_wdata  <= ex_mem_mem_read ? mem_rdata : ex_mem_alu_y;
            if (ex_mem_halt) halted <= 1'b1;

            // EX -> MEM
            ex_mem_op        <= id_ex_op;
            ex_mem_rd        <= id_ex_rd;
            ex_mem_alu_y     <= alu_y;
            ex_mem_addr16    <= {ex_ptr_hi, ex_ptr_lo} + {12'd0, id_ex_imm4};
            ex_mem_wdata     <= ex_fwd_b;
            ex_mem_reg_we    <= id_ex_reg_we;
            ex_mem_mem_read  <= id_ex_mem_read;
            ex_mem_mem_write <= id_ex_mem_write;
            ex_mem_halt      <= id_ex_halt;

            // ID -> EX (flush on branch or load-use stall)
            if (take_branch || load_use_hazard) begin
                id_ex_op        <= OP_NOP;
                id_ex_reg_we    <= 1'b0;
                id_ex_mem_read  <= 1'b0;
                id_ex_mem_write <= 1'b0;
                id_ex_halt      <= 1'b0;
            end else begin
                id_ex_op        <= id_op;
                id_ex_rd        <= id_rd;
                id_ex_ra        <= (id_op == OP_LDB || id_op == OP_STB) ? 3'd6 : rf_raddr_a;
                id_ex_rb        <= (id_op == OP_STB) ? id_rd : (id_op == OP_LDB ? 3'd7 : rf_raddr_b);
                id_ex_val_a     <= (mem_wb_reg_we && mem_wb_rd != 3'd0 && mem_wb_rd == rf_raddr_a) ? mem_wb_wdata : rf_rdata_a;
                id_ex_val_b     <= (mem_wb_reg_we && mem_wb_rd != 3'd0 && mem_wb_rd == rf_raddr_b) ? mem_wb_wdata : rf_rdata_b;
                id_ex_r7        <= (mem_wb_reg_we && mem_wb_rd == 3'd7) ? mem_wb_wdata : rf_r7_val;
                id_ex_imm8      <= id_imm8;
                id_ex_imm4      <= id_imm4;
                id_ex_pc        <= if_id_pc;
                id_ex_reg_we    <= id_writes_reg;
                id_ex_mem_read  <= id_reads_mem;
                id_ex_mem_write <= id_writes_mem;
                id_ex_halt      <= id_is_halt;
            end

            // IF -> ID & PC update
            if (take_branch) begin
                pc       <= branch_target;
                if_id_ir <= 16'h0000;
            end else if (!load_use_hazard) begin
                if_id_ir <= imem_data;
                if_id_pc <= pc;
                pc       <= pc + 8'd1;
            end
        end
    end
end
endmodule
