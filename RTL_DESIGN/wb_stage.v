// ============================================================
// Stage 6: Write Back (WB)
// - Writes result to register file
// - Combinational: passes data to reg file write port
// ============================================================

module wb_stage (
    input  wire [31:0] in_result,
    input  wire [3:0]  in_rd,
    input  wire        in_reg_write,
    input  wire        in_valid,
    output wire [3:0]  wb_rd,
    output wire [31:0] wb_data,
    output wire        wb_we
);

    assign wb_rd   = in_rd;
    assign wb_data = in_result;
    assign wb_we   = in_reg_write & in_valid;

endmodule
