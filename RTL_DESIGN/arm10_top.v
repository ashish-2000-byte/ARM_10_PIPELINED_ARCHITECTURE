// ============================================================
// ARM10TDMI - 6-Stage Pipelined RISC Processor (Top Module)
// Stages: Fetch -> Issue -> Decode -> Execute -> Memory -> Writeback
// ============================================================

module arm10_top (
    input  wire        clk,
    input  wire        rst_n,
    // Instruction Memory Interface
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_data,
    // Data Memory Interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire [3:0]  dmem_be,
    input  wire [31:0] dmem_rdata,
    // Interrupt inputs
    input  wire        irq,
    input  wire        fiq
);

    // -------------------------------------------------------
    // Internal wires between stages
    // -------------------------------------------------------

    // IF -> II
    wire [31:0] if_ii_pc;
    wire [31:0] if_ii_instr;
    wire        if_ii_valid;

    // II -> ID
    wire [31:0] ii_id_pc;
    wire [31:0] ii_id_instr;
    wire        ii_id_valid;

    // ID -> EXE
    wire [31:0] id_exe_pc;
    wire [31:0] id_exe_op1;
    wire [31:0] id_exe_op2;
    wire [3:0]  id_exe_rd;
    wire [3:0]  id_exe_rn;
    wire [3:0]  id_exe_rm;
    wire [4:0]  id_exe_alu_op;
    wire        id_exe_mem_read;
    wire        id_exe_mem_write;
    wire        id_exe_reg_write;
    wire        id_exe_branch;
    wire [31:0] id_exe_branch_target;
    wire        id_exe_valid;
    wire [3:0]  id_exe_cond;
    wire [31:0] id_exe_cpsr;   // CPSR forwarded through ID pipeline register

    // EXE -> MEM
    wire [31:0] exe_mem_pc;
    wire [31:0] exe_mem_alu_result;
    wire [31:0] exe_mem_store_data;
    wire [3:0]  exe_mem_rd;
    wire        exe_mem_mem_read;
    wire        exe_mem_mem_write;
    wire        exe_mem_reg_write;
    wire        exe_mem_valid;
    wire [3:0]  exe_mem_be;
    wire        exe_mem_branch_taken;
    wire [31:0] exe_mem_branch_target;

    // MEM -> WB
    wire [31:0] mem_wb_result;
    wire [3:0]  mem_wb_rd;
    wire        mem_wb_reg_write;
    wire        mem_wb_valid;

    // Writeback to register file
    wire [3:0]  wb_rd;
    wire [31:0] wb_data;
    wire        wb_we;

    // Branch / flush signals
    wire        branch_taken;
    wire [31:0] branch_target;

    // Hazard / stall signals
    wire        stall_if;
    wire        stall_ii;
    wire        flush_id;
    wire        flush_exe;

    // Register file read ports (ID stage)
    wire [3:0]  rf_raddr1, rf_raddr2;
    wire [31:0] rf_rdata1, rf_rdata2;

    // CPSR
    wire [31:0] cpsr;
    wire        cpsr_we;
    wire [31:0] cpsr_wdata;

    // -------------------------------------------------------
    // Register File (16 x 32-bit)
    // -------------------------------------------------------
    register_file u_regfile (
        .clk    (clk),
        .rst_n  (rst_n),
        .raddr1 (rf_raddr1),
        .raddr2 (rf_raddr2),
        .rdata1 (rf_rdata1),
        .rdata2 (rf_rdata2),
        .we     (wb_we),
        .waddr  (wb_rd),
        .wdata  (wb_data)
    );

    // -------------------------------------------------------
    // CPSR Register
    // -------------------------------------------------------
    cpsr_reg u_cpsr (
        .clk   (clk),
        .rst_n (rst_n),
        .we    (cpsr_we),
        .wdata (cpsr_wdata),
        .cpsr  (cpsr)
    );

    // -------------------------------------------------------
    // Stage 1: Instruction Fetch (IF)
    // -------------------------------------------------------
    if_stage u_if (
        .clk           (clk),
        .rst_n         (rst_n),
        .stall         (stall_if),
        .branch_taken  (branch_taken),
        .branch_target (branch_target),
        .imem_addr     (imem_addr),
        .imem_data     (imem_data),
        .irq           (irq),
        .fiq           (fiq),
        .out_pc        (if_ii_pc),
        .out_instr     (if_ii_instr),
        .out_valid     (if_ii_valid)
    );

    // -------------------------------------------------------
    // Stage 2: Instruction Issue (II)
    // -------------------------------------------------------
    ii_stage u_ii (
        .clk       (clk),
        .rst_n     (rst_n),
        .stall     (stall_ii),
        .flush     (flush_id),
        .in_pc     (if_ii_pc),
        .in_instr  (if_ii_instr),
        .in_valid  (if_ii_valid),
        .out_pc    (ii_id_pc),
        .out_instr (ii_id_instr),
        .out_valid (ii_id_valid)
    );

    // -------------------------------------------------------
    // Stage 3: Instruction Decode & Register Read (ID)
    // -------------------------------------------------------
    id_stage u_id (
        .clk                (clk),
        .rst_n              (rst_n),
        .flush              (flush_id),
        .in_pc              (ii_id_pc),
        .in_instr           (ii_id_instr),
        .in_valid           (ii_id_valid),
        .cpsr               (cpsr),
        // Register file ports
        .rf_raddr1          (rf_raddr1),
        .rf_raddr2          (rf_raddr2),
        .rf_rdata1          (rf_rdata1),
        .rf_rdata2          (rf_rdata2),
        // Forwarding inputs
        .fwd_exe_rd         (exe_mem_rd),
        .fwd_exe_data       (exe_mem_alu_result),
        .fwd_exe_valid      (exe_mem_reg_write),
        .fwd_mem_rd         (mem_wb_rd),
        .fwd_mem_data       (mem_wb_result),
        .fwd_mem_valid      (mem_wb_reg_write),
        // Outputs to EXE
        .out_pc             (id_exe_pc),
        .out_op1            (id_exe_op1),
        .out_op2            (id_exe_op2),
        .out_rd             (id_exe_rd),
        .out_rn             (id_exe_rn),
        .out_rm             (id_exe_rm),
        .out_alu_op         (id_exe_alu_op),
        .out_mem_read       (id_exe_mem_read),
        .out_mem_write      (id_exe_mem_write),
        .out_reg_write      (id_exe_reg_write),
        .out_branch         (id_exe_branch),
        .out_branch_target  (id_exe_branch_target),
        .out_cond           (id_exe_cond),
        .out_cpsr           (id_exe_cpsr),
        .out_valid          (id_exe_valid)
    );

    // -------------------------------------------------------
    // Stage 4: Execute (EXE)
    // -------------------------------------------------------
    exe_stage u_exe (
        .clk              (clk),
        .rst_n            (rst_n),
        .flush            (flush_exe),
        .in_pc            (id_exe_pc),
        .in_op1           (id_exe_op1),
        .in_op2           (id_exe_op2),
        .in_rd            (id_exe_rd),
        .in_alu_op        (id_exe_alu_op),
        .in_mem_read      (id_exe_mem_read),
        .in_mem_write     (id_exe_mem_write),
        .in_reg_write     (id_exe_reg_write),
        .in_branch        (id_exe_branch),
        .in_branch_target (id_exe_branch_target),
        .in_cond          (id_exe_cond),
        .in_store_data    (rf_rdata2),
        .in_valid         (id_exe_valid),
        .cpsr             (id_exe_cpsr),
        .cpsr_we          (cpsr_we),
        .cpsr_wdata       (cpsr_wdata),
        // Outputs
        .out_pc           (exe_mem_pc),
        .out_alu_result   (exe_mem_alu_result),
        .out_store_data   (exe_mem_store_data),
        .out_rd           (exe_mem_rd),
        .out_mem_read     (exe_mem_mem_read),
        .out_mem_write    (exe_mem_mem_write),
        .out_reg_write    (exe_mem_reg_write),
        .out_be           (exe_mem_be),
        .out_branch_taken (exe_mem_branch_taken),
        .out_branch_target(exe_mem_branch_target),
        .out_valid        (exe_mem_valid)
    );

    // Branch control
    assign branch_taken  = exe_mem_branch_taken;
    assign branch_target = exe_mem_branch_target;
    assign flush_exe     = branch_taken;
    assign flush_id      = branch_taken;

    // -------------------------------------------------------
    // Stage 5: Memory Access (MEM)
    // -------------------------------------------------------
    mem_stage u_mem (
        .clk           (clk),
        .rst_n         (rst_n),
        .in_alu_result (exe_mem_alu_result),
        .in_store_data (exe_mem_store_data),
        .in_rd         (exe_mem_rd),
        .in_mem_read   (exe_mem_mem_read),
        .in_mem_write  (exe_mem_mem_write),
        .in_reg_write  (exe_mem_reg_write),
        .in_be         (exe_mem_be),
        .in_valid      (exe_mem_valid),
        // Data memory interface
        .dmem_addr     (dmem_addr),
        .dmem_wdata    (dmem_wdata),
        .dmem_we       (dmem_we),
        .dmem_be       (dmem_be),
        .dmem_rdata    (dmem_rdata),
        // Outputs to WB
        .out_result    (mem_wb_result),
        .out_rd        (mem_wb_rd),
        .out_reg_write (mem_wb_reg_write),
        .out_valid     (mem_wb_valid)
    );

    // -------------------------------------------------------
    // Stage 6: Write Back (WB)
    // -------------------------------------------------------
    wb_stage u_wb (
        .in_result    (mem_wb_result),
        .in_rd        (mem_wb_rd),
        .in_reg_write (mem_wb_reg_write),
        .in_valid     (mem_wb_valid),
        .wb_rd        (wb_rd),
        .wb_data      (wb_data),
        .wb_we        (wb_we)
    );

    // -------------------------------------------------------
    // Hazard Detection Unit
    // -------------------------------------------------------
    hazard_unit u_hazard (
        .id_rn        (id_exe_rn),
        .id_rm        (id_exe_rm),
        .exe_rd       (exe_mem_rd),
        .exe_mem_read (exe_mem_mem_read),
        .stall_if     (stall_if),
        .stall_ii     (stall_ii)
    );

    // Suppress unused warning for exe_mem_pc (only used in debug/monitoring)
    // Wire is kept for visibility in simulation
    wire [31:0] unused_exe_mem_pc;
    assign unused_exe_mem_pc = exe_mem_pc;

endmodule
