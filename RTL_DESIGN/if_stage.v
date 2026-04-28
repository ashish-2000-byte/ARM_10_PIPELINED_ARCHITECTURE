// ============================================================
// Stage 1: Instruction Fetch (IF)
// ============================================================

module if_stage (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        branch_taken,
    input  wire [31:0] branch_target,
    // Instruction memory
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_data,
    // Interrupts
    input  wire        irq,
    input  wire        fiq,
    // Pipeline outputs
    output reg  [31:0] out_pc,
    output reg  [31:0] out_instr,
    output reg         out_valid
);

    // -------------------------------------------------------
    // Parameters / constants
    // -------------------------------------------------------
    localparam IRQ_VECTOR = 32'h00000018;
    localparam FIQ_VECTOR = 32'h0000001C;
    localparam RST_VECTOR = 32'h00000000;
    localparam ARM_NOP    = 32'hE1A00000;
    localparam PC_INC     = 32'd4;

    // -------------------------------------------------------
    // Program Counter register
    // -------------------------------------------------------
    reg  [31:0] pc;
    reg  [31:0] next_pc;

    // -------------------------------------------------------
    // Next-PC combinational logic
    // -------------------------------------------------------
    always @(*) begin : next_pc_logic
        if (fiq) begin
            next_pc = FIQ_VECTOR;
        end else if (irq) begin
            next_pc = IRQ_VECTOR;
        end else if (branch_taken) begin
            next_pc = branch_target;
        end else if (!stall) begin
            next_pc = pc + PC_INC;
        end else begin
            next_pc = pc;
        end
    end

    // -------------------------------------------------------
    // Sequential: PC and pipeline output registers
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : fetch_seq
        if (!rst_n) begin
            pc        <= RST_VECTOR;
            out_pc    <= 32'h00000000;
            out_instr <= ARM_NOP;
            out_valid <= 1'b0;
        end else begin
            pc <= next_pc;
            if (branch_taken) begin
                // Flush: insert NOP bubble
                out_instr <= ARM_NOP;
                out_valid <= 1'b0;
                out_pc    <= pc;
            end else if (!stall) begin
                out_pc    <= pc;
                out_instr <= imem_data;
                out_valid <= 1'b1;
            end
            // else: stall — hold current values
        end
    end

    // -------------------------------------------------------
    // Instruction memory address = current PC (combinational)
    // -------------------------------------------------------
    assign imem_addr = pc;

endmodule
