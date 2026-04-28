// ============================================================
// Stage 5: Memory Access (MEM)
// - Load / Store to data memory
// - Byte enable support
// ============================================================

module mem_stage (
    input  wire        clk,
    input  wire        rst_n,
    // From EXE
    input  wire [31:0] in_alu_result,
    input  wire [31:0] in_store_data,
    input  wire [3:0]  in_rd,
    input  wire        in_mem_read,
    input  wire        in_mem_write,
    input  wire        in_reg_write,
    input  wire [3:0]  in_be,
    input  wire        in_valid,
    // Data memory interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire [3:0]  dmem_be,
    input  wire [31:0] dmem_rdata,
    // To WB
    output reg  [31:0] out_result,
    output reg  [3:0]  out_rd,
    output reg         out_reg_write,
    output reg         out_valid
);

    // -------------------------------------------------------
    // Data memory combinational drive
    // -------------------------------------------------------
    assign dmem_addr  = in_alu_result;
    assign dmem_wdata = in_store_data;
    assign dmem_we    = in_mem_write & in_valid;
    assign dmem_be    = in_be;

    // -------------------------------------------------------
    // Pipeline register: MEM -> WB
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : mem_pipe_reg
        if (!rst_n) begin
            out_result    <= 32'h00000000;
            out_rd        <= 4'h0;
            out_reg_write <= 1'b0;
            out_valid     <= 1'b0;
        end else begin
            out_rd        <= in_rd;
            out_reg_write <= in_reg_write & in_valid;
            out_valid     <= in_valid;
            if (in_mem_read & in_valid) begin
                out_result <= dmem_rdata;
            end else begin
                out_result <= in_alu_result;
            end
        end
    end

endmodule
