// ============================================================
// Stage 3: Instruction Decode & Register Read (ID)
// ARM32 Instruction Format Decoding
// Condition codes, ALU op, register indices
// Forwarding from EXE and MEM stages
// ============================================================

module id_stage (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        flush,
    // From II
    input  wire [31:0] in_pc,
    input  wire [31:0] in_instr,
    input  wire        in_valid,
    // CPSR for condition evaluation (passed through to pipeline)
    input  wire [31:0] cpsr,
    // Register file read
    output wire [3:0]  rf_raddr1,
    output wire [3:0]  rf_raddr2,
    input  wire [31:0] rf_rdata1,
    input  wire [31:0] rf_rdata2,
    // Forwarding from EXE
    input  wire [3:0]  fwd_exe_rd,
    input  wire [31:0] fwd_exe_data,
    input  wire        fwd_exe_valid,
    // Forwarding from MEM
    input  wire [3:0]  fwd_mem_rd,
    input  wire [31:0] fwd_mem_data,
    input  wire        fwd_mem_valid,
    // To EXE
    output reg  [31:0] out_pc,
    output reg  [31:0] out_op1,
    output reg  [31:0] out_op2,
    output reg  [3:0]  out_rd,
    output reg  [3:0]  out_rn,
    output reg  [3:0]  out_rm,
    output reg  [4:0]  out_alu_op,
    output reg         out_mem_read,
    output reg         out_mem_write,
    output reg         out_reg_write,
    output reg         out_branch,
    output reg  [31:0] out_branch_target,
    output reg  [3:0]  out_cond,
    output reg  [31:0] out_cpsr,
    output reg         out_valid
);

    // -------------------------------------------------------
    // ALU opcodes (5-bit internal encoding)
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
    localparam ALU_NOP = 5'd31;

    // -------------------------------------------------------
    // ARM Instruction field extraction
    // -------------------------------------------------------
    wire [3:0]  cond         = in_instr[31:28];
    wire [2:0]  instr_type   = in_instr[27:25];
    wire [3:0]  rn           = in_instr[19:16];
    wire [3:0]  rd           = in_instr[15:12];
    wire [3:0]  rm           = in_instr[3:0];
    wire [3:0]  opcode       = in_instr[24:21];
    wire        imm_flag     = in_instr[25];
    wire [11:0] imm12        = in_instr[11:0];
    wire [23:0] branch_offset= in_instr[23:0];
    wire        link_bit     = in_instr[24];
    wire [4:0]  shift_amt    = in_instr[11:7];
    wire [1:0]  shift_type   = in_instr[6:5];

    // -------------------------------------------------------
    // Immediate value expansion (ARM rotate-right)
    // imm32 = ROR(imm8, rot*2)
    // -------------------------------------------------------
    wire [7:0]  imm8  = imm12[7:0];
    wire [4:0]  rot2  = {imm12[11:8], 1'b0}; // rot * 2, 5-bit
    wire [31:0] imm32;
    // Barrel-shift rotate: split into two parts to avoid LRGOPR / CONSBS
    wire [31:0] rot_lo = {{24{1'b0}}, imm8} >> rot2;
    wire [5:0]  rot_hi_amt = 6'd32 - {1'b0, rot2};
    wire [31:0] rot_hi = {{24{1'b0}}, imm8} << rot_hi_amt[4:0];
    assign imm32 = rot_lo | rot_hi;

    // -------------------------------------------------------
    // Register file addresses
    // -------------------------------------------------------
    assign rf_raddr1 = rn;
    assign rf_raddr2 = rm;

    // -------------------------------------------------------
    // Forwarding MUX for operand 1 (Rn)
    // -------------------------------------------------------
    reg [31:0] op1_raw;

    always @(*) begin : fwd_op1_mux
        if (fwd_exe_valid && (fwd_exe_rd == rn) && (rn != 4'd0)) begin
            op1_raw = fwd_exe_data;
        end else if (fwd_mem_valid && (fwd_mem_rd == rn) && (rn != 4'd0)) begin
            op1_raw = fwd_mem_data;
        end else begin
            op1_raw = rf_rdata1;
        end
    end

    // -------------------------------------------------------
    // Forwarding MUX for operand 2 (Rm or immediate)
    // -------------------------------------------------------
    reg [31:0] op2_raw;

    always @(*) begin : fwd_op2_mux
        if (imm_flag) begin
            op2_raw = imm32;
        end else begin
            if (fwd_exe_valid && (fwd_exe_rd == rm) && (rm != 4'd0)) begin
                op2_raw = fwd_exe_data;
            end else if (fwd_mem_valid && (fwd_mem_rd == rm) && (rm != 4'd0)) begin
                op2_raw = fwd_mem_data;
            end else begin
                op2_raw = rf_rdata2;
            end
        end
    end

    // -------------------------------------------------------
    // Barrel Shifter (combinational) - uses unsigned arithmetic
    // -------------------------------------------------------
    reg [31:0] shifted_op2;
    reg [31:0] asr_tmp;

    always @(*) begin : barrel_shift
        asr_tmp = op2_raw >> shift_amt; // logical right shift
        // Sign extension for ASR
        if ((shift_amt != 5'd0) && op2_raw[31]) begin
            // Fill upper bits with 1s
            asr_tmp = asr_tmp | (~(32'hFFFFFFFF >> shift_amt));
        end

        case (shift_type)
            2'b00: shifted_op2 = op2_raw << shift_amt;                           // LSL
            2'b01: shifted_op2 = op2_raw >> shift_amt;                           // LSR
            2'b10: shifted_op2 = asr_tmp;                                        // ASR
            2'b11: shifted_op2 = (op2_raw >> shift_amt) |
                                  (op2_raw << (5'd31 - shift_amt + 5'd1));        // ROR
            default: shifted_op2 = op2_raw;
        endcase
    end

    // -------------------------------------------------------
    // Instruction decode (combinational)
    // -------------------------------------------------------
    reg [4:0]  dec_alu_op;
    reg        dec_mem_read;
    reg        dec_mem_write;
    reg        dec_reg_write;
    reg        dec_branch;
    reg [31:0] dec_branch_target;
    reg [31:0] dec_op2_final;

    // Branch target: PC + 8 + SignExt(offset << 2)
    wire [31:0] pc_plus8         = in_pc + 32'd8;
    wire [31:0] branch_off_sext  = {{6{branch_offset[23]}}, branch_offset, 2'b00};
    wire [31:0] branch_tgt_calc  = pc_plus8 + branch_off_sext;

    // Load/store sign-extended 12-bit offset
    wire [31:0] ls_offset_sext = {{20{in_instr[11]}}, in_instr[11:0]};

    // Data-proc: no-writeback opcodes (TST, TEQ, CMP, CMN)
    wire no_wb = (opcode == 4'b1000) || (opcode == 4'b1001) ||
                 (opcode == 4'b1010) || (opcode == 4'b1011);

    always @(*) begin : decode_logic
        dec_alu_op        = ALU_NOP;
        dec_mem_read      = 1'b0;
        dec_mem_write     = 1'b0;
        dec_reg_write     = 1'b0;
        dec_branch        = 1'b0;
        dec_branch_target = 32'h00000000;
        dec_op2_final     = imm_flag ? imm32 : shifted_op2;

        case (instr_type)
            3'b000,
            3'b001: begin // Data Processing
                dec_reg_write = ~no_wb;
                case (opcode)
                    4'b0000: dec_alu_op = ALU_AND;
                    4'b0001: dec_alu_op = ALU_EOR;
                    4'b0010: dec_alu_op = ALU_SUB;
                    4'b0011: dec_alu_op = ALU_RSB;
                    4'b0100: dec_alu_op = ALU_ADD;
                    4'b0101: dec_alu_op = ALU_ADC;
                    4'b0110: dec_alu_op = ALU_SBC;
                    4'b0111: dec_alu_op = ALU_RSC;
                    4'b1000: dec_alu_op = ALU_TST;
                    4'b1001: dec_alu_op = ALU_TEQ;
                    4'b1010: dec_alu_op = ALU_CMP;
                    4'b1011: dec_alu_op = ALU_CMN;
                    4'b1100: dec_alu_op = ALU_ORR;
                    4'b1101: dec_alu_op = ALU_MOV;
                    4'b1110: dec_alu_op = ALU_BIC;
                    4'b1111: dec_alu_op = ALU_MVN;
                    default: dec_alu_op = ALU_NOP;
                endcase
            end
            3'b010,
            3'b011: begin // Load/Store word
                dec_alu_op    = ALU_ADD;
                dec_mem_read  =  in_instr[20]; // L bit
                dec_mem_write = ~in_instr[20];
                dec_reg_write =  in_instr[20];
                dec_op2_final = ls_offset_sext;
            end
            3'b100: begin // Load/Store Multiple (LDM/STM)
                dec_alu_op    = ALU_MOV;
                dec_mem_read  =  in_instr[20];
                dec_mem_write = ~in_instr[20];
                dec_reg_write =  in_instr[20];
            end
            3'b101: begin // Branch / Branch with Link
                dec_branch        = 1'b1;
                dec_alu_op        = ALU_NOP;
                dec_reg_write     = link_bit; // BL writes to R14
                dec_branch_target = branch_tgt_calc;
            end
            default: begin
                dec_alu_op = ALU_NOP;
            end
        endcase
    end

    // -------------------------------------------------------
    // Pipeline Register: ID -> EXE
    // Reset and flush are separate conditions (fixes CLKENF / ARNSOP)
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : id_pipe_reg
        if (!rst_n) begin
            out_pc            <= 32'h00000000;
            out_op1           <= 32'h00000000;
            out_op2           <= 32'h00000000;
            out_rd            <= 4'h0;
            out_rn            <= 4'h0;
            out_rm            <= 4'h0;
            out_alu_op        <= ALU_NOP;
            out_mem_read      <= 1'b0;
            out_mem_write     <= 1'b0;
            out_reg_write     <= 1'b0;
            out_branch        <= 1'b0;
            out_branch_target <= 32'h00000000;
            out_cond          <= 4'hE;
            out_cpsr          <= 32'h00000000;
            out_valid         <= 1'b0;
        end else begin
            if (flush) begin
                out_pc            <= 32'h00000000;
                out_op1           <= 32'h00000000;
                out_op2           <= 32'h00000000;
                out_rd            <= 4'h0;
                out_rn            <= 4'h0;
                out_rm            <= 4'h0;
                out_alu_op        <= ALU_NOP;
                out_mem_read      <= 1'b0;
                out_mem_write     <= 1'b0;
                out_reg_write     <= 1'b0;
                out_branch        <= 1'b0;
                out_branch_target <= 32'h00000000;
                out_cond          <= 4'hE;
                out_cpsr          <= 32'h00000000;
                out_valid         <= 1'b0;
            end else begin
                out_pc            <= in_pc;
                out_op1           <= op1_raw;
                out_op2           <= dec_op2_final;
                out_rd            <= rd;
                out_rn            <= rn;
                out_rm            <= rm;
                out_alu_op        <= dec_alu_op;
                out_mem_read      <= dec_mem_read  & in_valid;
                out_mem_write     <= dec_mem_write & in_valid;
                out_reg_write     <= dec_reg_write & in_valid;
                out_branch        <= dec_branch    & in_valid;
                out_branch_target <= dec_branch_target;
                out_cond          <= cond;
                out_cpsr          <= cpsr;
                out_valid         <= in_valid;
            end
        end
    end

endmodule
