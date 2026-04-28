// ============================================================
// Stage 4: Execute (EXE)
// - ALU: ADD, SUB, AND, OR, XOR, MOV, CMP, MUL etc.
// - Condition code evaluation (NZCV)
// - Branch resolution
// - CPSR update
// ============================================================

module exe_stage (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        flush,
    // From ID
    input  wire [31:0] in_pc,
    input  wire [31:0] in_op1,
    input  wire [31:0] in_op2,
    input  wire [3:0]  in_rd,
    input  wire [4:0]  in_alu_op,
    input  wire        in_mem_read,
    input  wire        in_mem_write,
    input  wire        in_reg_write,
    input  wire        in_branch,
    input  wire [31:0] in_branch_target,
    input  wire [3:0]  in_cond,
    input  wire [31:0] in_store_data,
    input  wire        in_valid,
    // CPSR (forwarded from ID pipeline register)
    input  wire [31:0] cpsr,
    output reg         cpsr_we,
    output reg  [31:0] cpsr_wdata,
    // To MEM
    output reg  [31:0] out_pc,
    output reg  [31:0] out_alu_result,
    output reg  [31:0] out_store_data,
    output reg  [3:0]  out_rd,
    output reg         out_mem_read,
    output reg         out_mem_write,
    output reg         out_reg_write,
    output reg  [3:0]  out_be,
    output reg         out_branch_taken,
    output reg  [31:0] out_branch_target,
    output reg         out_valid
);

    // -------------------------------------------------------
    // ALU opcodes
    // -------------------------------------------------------
    localparam ALU_AND = 5'd0;
    localparam ALU_EOR = 5'd1;
    localparam ALU_SUB = 5'd2;
    localparam ALU_RSB = 5'd3;
    localparam ALU_ADD = 5'd4;
    localparam ALU_ADC = 5'd5;
    localparam ALU_SBC = 5'd6;
    localparam ALU_RSC = 5'd7;
    localparam ALU_TST = 5'd8;
    localparam ALU_TEQ = 5'd9;
    localparam ALU_CMP = 5'd10;
    localparam ALU_CMN = 5'd11;
    localparam ALU_ORR = 5'd12;
    localparam ALU_MOV = 5'd13;
    localparam ALU_BIC = 5'd14;
    localparam ALU_MVN = 5'd15;
    localparam ALU_MUL = 5'd16;

    // -------------------------------------------------------
    // CPSR flags
    // -------------------------------------------------------
    wire flag_n = cpsr[31];
    wire flag_z = cpsr[30];
    wire flag_c = cpsr[29];
    wire flag_v = cpsr[28];

    // -------------------------------------------------------
    // ALU Operation
    // -------------------------------------------------------
    reg  [31:0] alu_result;
    reg         alu_cout;
    reg         alu_overflow;

    // Carry/overflow helpers - use 33-bit intermediates
    wire [32:0] add33 = {1'b0, in_op1} + {1'b0, in_op2};
    wire [32:0] sub33 = {1'b0, in_op1} - {1'b0, in_op2};
    wire [32:0] cmn33 = {1'b0, in_op1} + {1'b0, in_op2};
    wire [32:0] cmp33 = {1'b0, in_op1} - {1'b0, in_op2};

    // ADC/SBC carry extension
    wire [32:0] adc33 = {1'b0, in_op1} + {1'b0, in_op2} + {32'd0, flag_c};
    wire [32:0] sbc33 = {1'b0, in_op1} - {1'b0, in_op2} - {32'd0, ~flag_c};
    wire [32:0] rsc33 = {1'b0, in_op2} - {1'b0, in_op1} - {32'd0, ~flag_c};
    wire [32:0] rsb33 = {1'b0, in_op2} - {1'b0, in_op1};
    wire [31:0] mul32 = in_op1 * in_op2;

    // Overflow detection for ADD
    wire add_ov = (~(in_op1[31] ^ in_op2[31])) & (add33[31] ^ in_op1[31]);
    // Overflow detection for SUB
    wire sub_ov = (in_op1[31] ^ in_op2[31]) & (sub33[31] ^ in_op1[31]);

    always @(*) begin : alu_comb
        alu_result   = 32'h00000000;
        alu_cout     = 1'b0;
        alu_overflow = 1'b0;
        case (in_alu_op)
            ALU_AND: begin
                alu_result = in_op1 & in_op2;
            end
            ALU_EOR: begin
                alu_result = in_op1 ^ in_op2;
            end
            ALU_SUB: begin
                alu_result   = sub33[31:0];
                alu_cout     = sub33[32];
                alu_overflow = sub_ov;
            end
            ALU_RSB: begin
                alu_result = rsb33[31:0];
                alu_cout   = rsb33[32];
            end
            ALU_ADD: begin
                alu_result   = add33[31:0];
                alu_cout     = add33[32];
                alu_overflow = add_ov;
            end
            ALU_ADC: begin
                alu_result = adc33[31:0];
                alu_cout   = adc33[32];
            end
            ALU_SBC: begin
                alu_result = sbc33[31:0];
                alu_cout   = sbc33[32];
            end
            ALU_RSC: begin
                alu_result = rsc33[31:0];
                alu_cout   = rsc33[32];
            end
            ALU_TST: begin
                alu_result = in_op1 & in_op2; // flags only
            end
            ALU_TEQ: begin
                alu_result = in_op1 ^ in_op2; // flags only
            end
            ALU_CMP: begin
                alu_result   = cmp33[31:0];   // flags only
                alu_cout     = cmp33[32];
                alu_overflow = sub_ov;
            end
            ALU_CMN: begin
                alu_result   = cmn33[31:0];   // flags only
                alu_cout     = cmn33[32];
                alu_overflow = add_ov;
            end
            ALU_ORR: begin
                alu_result = in_op1 | in_op2;
            end
            ALU_MOV: begin
                alu_result = in_op2;
            end
            ALU_BIC: begin
                alu_result = in_op1 & (~in_op2);
            end
            ALU_MVN: begin
                alu_result = ~in_op2;
            end
            ALU_MUL: begin
                alu_result = mul32;
            end
            default: begin
                alu_result = 32'h00000000;
            end
        endcase
    end

    // -------------------------------------------------------
    // CPSR flag outputs
    // -------------------------------------------------------
    wire new_n = alu_result[31];
    wire new_z = (alu_result == 32'h00000000);
    wire new_c = alu_cout;
    wire new_v = alu_overflow;

    // -------------------------------------------------------
    // Condition Code Check (uses cpsr flags, not new flags)
    // -------------------------------------------------------
    reg cond_pass;
    always @(*) begin : cond_check
        case (in_cond)
            4'b0000: cond_pass = flag_z;                       // EQ
            4'b0001: cond_pass = ~flag_z;                      // NE
            4'b0010: cond_pass = flag_c;                       // CS/HS
            4'b0011: cond_pass = ~flag_c;                      // CC/LO
            4'b0100: cond_pass = flag_n;                       // MI
            4'b0101: cond_pass = ~flag_n;                      // PL
            4'b0110: cond_pass = flag_v;                       // VS
            4'b0111: cond_pass = ~flag_v;                      // VC
            4'b1000: cond_pass = flag_c & ~flag_z;             // HI
            4'b1001: cond_pass = ~flag_c | flag_z;             // LS
            4'b1010: cond_pass = ~(flag_n ^ flag_v);           // GE
            4'b1011: cond_pass = flag_n ^ flag_v;              // LT
            4'b1100: cond_pass = ~flag_z & ~(flag_n ^ flag_v); // GT
            4'b1101: cond_pass = flag_z | (flag_n ^ flag_v);   // LE
            4'b1110: cond_pass = 1'b1;                         // AL
            4'b1111: cond_pass = 1'b1;                         // Reserved/AL
            default: cond_pass = 1'b0;
        endcase
    end

    // -------------------------------------------------------
    // Flag-update qualifying conditions (without MPCMPE)
    // -------------------------------------------------------
    wire flag_update_op;
    assign flag_update_op = (in_alu_op == ALU_CMP) | (in_alu_op == ALU_CMN) |
                            (in_alu_op == ALU_TST) | (in_alu_op == ALU_TEQ) |
                            (in_alu_op == ALU_ADD) | (in_alu_op == ALU_SUB) |
                            (in_alu_op == ALU_AND) | (in_alu_op == ALU_ORR);

    // -------------------------------------------------------
    // Pipeline Register: EXE -> MEM
    // Reset and flush are separate conditions (fixes CLKENF / ARNSOP)
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : exe_pipe_reg
        if (!rst_n) begin
            out_pc            <= 32'h00000000;
            out_alu_result    <= 32'h00000000;
            out_store_data    <= 32'h00000000;
            out_rd            <= 4'h0;
            out_mem_read      <= 1'b0;
            out_mem_write     <= 1'b0;
            out_reg_write     <= 1'b0;
            out_be            <= 4'b1111;
            out_branch_taken  <= 1'b0;
            out_branch_target <= 32'h00000000;
            out_valid         <= 1'b0;
            cpsr_we           <= 1'b0;
            cpsr_wdata        <= 32'h00000000;
        end else begin
            if (flush) begin
                out_pc            <= 32'h00000000;
                out_alu_result    <= 32'h00000000;
                out_store_data    <= 32'h00000000;
                out_rd            <= 4'h0;
                out_mem_read      <= 1'b0;
                out_mem_write     <= 1'b0;
                out_reg_write     <= 1'b0;
                out_be            <= 4'b1111;
                out_branch_taken  <= 1'b0;
                out_branch_target <= 32'h00000000;
                out_valid         <= 1'b0;
                cpsr_we           <= 1'b0;
                cpsr_wdata        <= 32'h00000000;
            end else begin
                out_pc            <= in_pc;
                out_alu_result    <= alu_result;
                out_store_data    <= in_store_data;
                out_rd            <= in_rd;
                out_mem_read      <= in_mem_read  & in_valid & cond_pass;
                out_mem_write     <= in_mem_write & in_valid & cond_pass;
                out_reg_write     <= in_reg_write & in_valid & cond_pass;
                out_be            <= 4'b1111; // 32-bit word access
                out_branch_taken  <= in_branch & in_valid & cond_pass;
                out_branch_target <= in_branch_target;
                out_valid         <= in_valid & cond_pass;
                cpsr_we           <= in_valid & cond_pass & flag_update_op;
                cpsr_wdata        <= {new_n, new_z, new_c, new_v, cpsr[27:0]};
            end
        end
    end

endmodule
