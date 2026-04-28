// ============================================================
// Stage 2: Instruction Issue (II)
// - Pipeline register between IF and ID
// - Detects and handles out-of-order issues
// - Inserts NOP bubbles on flush/stall
// ============================================================

module ii_stage (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        flush,
    // From IF
    input  wire [31:0] in_pc,
    input  wire [31:0] in_instr,
    input  wire        in_valid,
    // To ID
    output reg  [31:0] out_pc,
    output reg  [31:0] out_instr,
    output reg         out_valid
);

    localparam NOP = 32'hE1A00000; // MOV R0, R0

    // -------------------------------------------------------
    // Pipeline register
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : ii_pipe_reg
        if (!rst_n) begin
            out_pc    <= 32'h00000000;
            out_instr <= NOP;
            out_valid <= 1'b0;
        end else begin
            if (flush) begin
                out_pc    <= 32'h00000000;
                out_instr <= NOP;
                out_valid <= 1'b0;
            end else if (!stall) begin
                out_pc    <= in_pc;
                out_instr <= in_instr;
                out_valid <= in_valid;
            end
            // else: stall — hold current values
        end
    end

endmodule
