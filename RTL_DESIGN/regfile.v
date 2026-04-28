// ============================================================
// Register File: 16 x 32-bit (R0 - R15)
// R15 = Program Counter, R14 = Link Register, R13 = Stack Pointer
// ============================================================
// `timescale removed for synthesis; add only in TB or wrapper

module register_file (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [3:0]  raddr1,
    input  wire [3:0]  raddr2,
    output reg  [31:0] rdata1,
    output reg  [31:0] rdata2,
    input  wire        we,
    input  wire [3:0]  waddr,
    input  wire [31:0] wdata
);

    // -------------------------------------------------------
    // Parameters
    // -------------------------------------------------------
    localparam REG_WIDTH  = 32;
    localparam NUM_REGS   = 16;
    localparam ZERO_REG   = 4'd0;
    localparam PC_REG     = 4'd15;

    // -------------------------------------------------------
    // Register array
    // -------------------------------------------------------
    reg [REG_WIDTH-1:0] regs [0:NUM_REGS-1];

    integer i;

    // -------------------------------------------------------
    // Read port 1 (combinational with write-forwarding)
    // -------------------------------------------------------
    always @(*) begin : read_port1
        if (we && (waddr == raddr1) && (raddr1 != ZERO_REG)) begin
            rdata1 = wdata;
        end else begin
            rdata1 = regs[raddr1];
        end
    end

    // -------------------------------------------------------
    // Read port 2 (combinational with write-forwarding)
    // -------------------------------------------------------
    always @(*) begin : read_port2
        if (we && (waddr == raddr2) && (raddr2 != ZERO_REG)) begin
            rdata2 = wdata;
        end else begin
            rdata2 = regs[raddr2];
        end
    end

    // -------------------------------------------------------
    // Write (synchronous, active-low async reset)
    // -------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin : write_proc
        if (!rst_n) begin
            for (i = 0; i < NUM_REGS; i = i + 1) begin
                regs[i] <= {REG_WIDTH{1'b0}};
            end
        end else begin
            if (we && (waddr != PC_REG)) begin
                regs[waddr] <= wdata;
            end
        end
    end

endmodule
