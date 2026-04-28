// ============================================================
// CPSR (Current Program Status Register)
// Bits[31:28] = N,Z,C,V  Bits[6:5] = I,F  Bits[4:0] = Mode
// ============================================================

module cpsr_reg (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        we,
    input  wire [31:0] wdata,
    output reg  [31:0] cpsr
);

    localparam USER_MODE = 32'h00000010; // User mode, IRQ/FIQ enabled

    // -------------------------------------------------------
    // CPSR update (synchronous, active-low async reset)
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : cpsr_proc
        if (!rst_n) begin
            cpsr <= USER_MODE;
        end else begin
            if (we) begin
                cpsr <= wdata;
            end
        end
    end

endmodule
