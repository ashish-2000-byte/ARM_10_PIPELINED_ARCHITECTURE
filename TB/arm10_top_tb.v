// ============================================================
// Testbench: arm10_top_tb
// Tests basic ARM instructions through the 6-stage pipeline:
//   MOV, ADD, SUB, AND, ORR, STR, LDR, CMP, B
// ============================================================
// NOTE: Testbench file. Not intended for synthesis.
// `timescale directive is acceptable here.
`timescale 1ns/1ps

module arm10_top_tb;

    // -------------------------------------------------------
    // Parameters
    // -------------------------------------------------------
    localparam DATA_WIDTH  = 32;
    localparam MEM_DEPTH   = 256;
    localparam ADDR_MSB    = 31;
    localparam BE_WIDTH    = 4;
    localparam SIM_CYCLES  = 40;
    localparam RST_CYCLES  = 3;
    localparam CLK_HALF    = 5;   // 10 ns period = 100 MHz

    // -------------------------------------------------------
    // DUT signals
    // -------------------------------------------------------
    reg                  clk;
    reg                  rst_n;
    reg                  irq;
    reg                  fiq;
    wire [ADDR_MSB:0]    imem_addr;
    reg  [DATA_WIDTH-1:0] imem_data;
    wire [ADDR_MSB:0]    dmem_addr;
    wire [DATA_WIDTH-1:0] dmem_wdata;
    wire                 dmem_we;
    wire [BE_WIDTH-1:0]  dmem_be;
    reg  [DATA_WIDTH-1:0] dmem_rdata;

    // -------------------------------------------------------
    // Instruction & Data Memories
    // -------------------------------------------------------
    localparam MEM_IDX_MSB = 7; // log2(MEM_DEPTH)-1

    reg [DATA_WIDTH-1:0] imem [0:MEM_DEPTH-1];
    reg [DATA_WIDTH-1:0] dmem [0:MEM_DEPTH-1];

    // -------------------------------------------------------
    // DUT instantiation
    // -------------------------------------------------------
    arm10_top dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_data  (imem_data),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_be    (dmem_be),
        .dmem_rdata (dmem_rdata),
        .irq        (irq),
        .fiq        (fiq)
    );

    // -------------------------------------------------------
    // Clock generation (proper event-triggered toggle)
    // -------------------------------------------------------
    initial begin : clk_init
        clk = 1'b0;
    end

    always begin : clk_gen
        #CLK_HALF clk = ~clk;
    end

    // -------------------------------------------------------
    // Instruction memory read (combinational)
    // -------------------------------------------------------
    always @(*) begin : imem_read
        imem_data = imem[imem_addr[MEM_IDX_MSB+2:2]];
    end

    // -------------------------------------------------------
    // Data memory read (combinational)
    // -------------------------------------------------------
    always @(*) begin : dmem_read
        dmem_rdata = dmem[dmem_addr[MEM_IDX_MSB+2:2]];
    end

    // -------------------------------------------------------
    // Data memory write (synchronous)
    // -------------------------------------------------------
    always @(posedge clk) begin : dmem_write
        if (dmem_we) begin
            dmem[dmem_addr[MEM_IDX_MSB+2:2]] <= dmem_wdata;
        end
    end

    // -------------------------------------------------------
    // Test Program Loader
    // -------------------------------------------------------
    //  ARM Condition: AL = 0xE (bits 31:28)
    //
    //  R0 = 5
    //  R1 = 3
    //  R2 = R0 + R1        ; ADD R2, R0, R1   -> R2 = 8
    //  R3 = R0 - R1        ; SUB R3, R0, R1   -> R3 = 2
    //  R4 = R0 & R1        ; AND R4, R0, R1   -> R4 = 1
    //  R5 = R0 | R1        ; ORR R5, R0, R1   -> R5 = 7
    //  STR R2, [R0, #0]    ; Store R2 to address R0 word index
    //  LDR R6, [R0, #0]    ; Load  R6 from same address -> R6 = 8
    //  CMP R2, R6          ; Compare R2 and R6 -> Z flag set
    //  MOV R7, #0xFF       ; R7 = 255
    //  B   PC+8            ; Branch forward (offset=0 -> PC+8)
    //  MOV R8, #0xDE       ; should be skipped (in branch shadow)
    //  MOV R9, #0xAD       ; branch lands here (imem[12])
    //  MOV R10, #0x42      ; R10 = 0x42
    //  NOP x5              ; pipeline drain
    // -------------------------------------------------------
    localparam NOP_INSTR = 32'hE1A00000; // MOV R0, R0

    integer idx;

    initial begin : load_program
        // Fill with NOPs
        for (idx = 0; idx < MEM_DEPTH; idx = idx + 1) begin
            imem[idx] = NOP_INSTR;
        end

        // MOV R0, #5
        imem[0]  = 32'hE3A00005;
        // MOV R1, #3
        imem[1]  = 32'hE3A01003;
        // ADD R2, R0, R1
        imem[2]  = 32'hE0802001;
        // SUB R3, R0, R1
        imem[3]  = 32'hE0403001;
        // AND R4, R0, R1
        imem[4]  = 32'hE0004001;
        // ORR R5, R0, R1
        imem[5]  = 32'hE1805001;
        // STR R2, [R0]
        imem[6]  = 32'hE5802000;
        // LDR R6, [R0]
        imem[7]  = 32'hE5906000;
        // CMP R2, R6
        imem[8]  = 32'hE1520006;
        // MOV R7, #0xFF
        imem[9]  = 32'hE3A070FF;
        // B +0  (PC+8 = imem[12])
        imem[10] = 32'hEA000000;
        // MOV R8, #0xDE  -- should be skipped
        imem[11] = 32'hE3A080DE;
        // MOV R9, #0xAD  -- branch lands here
        imem[12] = 32'hE3A090AD;
        // MOV R10, #0x42
        imem[13] = 32'hE3A0A042;
        // NOPs to drain pipeline
        imem[14] = NOP_INSTR;
        imem[15] = NOP_INSTR;
        imem[16] = NOP_INSTR;
        imem[17] = NOP_INSTR;
        imem[18] = NOP_INSTR;
    end

    // -------------------------------------------------------
    // Data memory initialization
    // -------------------------------------------------------
    integer midx;

    initial begin : init_dmem
        for (midx = 0; midx < MEM_DEPTH; midx = midx + 1) begin
            dmem[midx] = {DATA_WIDTH{1'b0}};
        end
    end

    // -------------------------------------------------------
    // Simulation control
    // -------------------------------------------------------
    integer cycle;
    integer regr;
    integer dmemi;

    initial begin : sim_ctrl
        rst_n = 1'b0;
        irq   = 1'b0;
        fiq   = 1'b0;

        // Release reset after RST_CYCLES
        repeat (RST_CYCLES) begin
            @(posedge clk);
        end
        rst_n = 1'b1;

        $display("==============================================");
        $display(" ARM10 6-Stage Pipeline Simulation Start");
        $display("==============================================");
        $display("Cycle | IF_PC  | II_PC  | ID_PC  | EX_PC  | WB_WE | WB_RD | WB_DATA");

        for (cycle = 0; cycle < SIM_CYCLES; cycle = cycle + 1) begin
            @(posedge clk);
            #1;
            $display(
                "%3d   | %6h | %6h | %6h | %6h | %1b     | R%-2d  | %8h",
                cycle,
                dut.imem_addr,
                dut.if_ii_pc,
                dut.ii_id_pc,
                dut.id_exe_pc,
                dut.wb_we,
                dut.wb_rd,
                dut.wb_data
            );
        end

        $display("");
        $display("==============================================");
        $display(" Register File Dump (R0-R15)");
        $display("==============================================");
        for (regr = 0; regr < 16; regr = regr + 1) begin
            $display("  R%-2d = 0x%08h", regr, dut.u_regfile.regs[regr]);
        end

        $display("");
        $display("==============================================");
        $display(" Data Memory Dump [0..7]");
        $display("==============================================");
        for (dmemi = 0; dmemi < 8; dmemi = dmemi + 1) begin
            $display("  MEM[%0d] = 0x%08h", dmemi, dmem[dmemi]);
        end

        $display("");
        $display("==============================================");
        $display(" CPSR = 0x%08h", dut.cpsr);
        $display(
            "  N=%b Z=%b C=%b V=%b",
            dut.cpsr[31], dut.cpsr[30],
            dut.cpsr[29], dut.cpsr[28]
        );
        $display("==============================================");
        $display(" Simulation Complete");
        $display("==============================================");

        $finish;
    end

    // -------------------------------------------------------
    // Timeout watchdog
    // -------------------------------------------------------
    initial begin : watchdog
        #10000;
        $display("TIMEOUT - simulation did not complete in time");
        $finish;
    end

endmodule
