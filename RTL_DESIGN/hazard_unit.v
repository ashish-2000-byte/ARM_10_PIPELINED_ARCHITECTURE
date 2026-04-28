// ============================================================
// Hazard Detection Unit
// Detects load-use hazards and generates stall signals
// ============================================================

module hazard_unit (
    input  wire [3:0]  id_rn,        // source reg 1 in decode
    input  wire [3:0]  id_rm,        // source reg 2 in decode
    input  wire [3:0]  exe_rd,       // destination reg in execute
    input  wire        exe_mem_read, // execute stage is a load
    output wire        stall_if,     // stall IF stage
    output wire        stall_ii      // stall II stage
);

    // Load-use hazard: EXE is a load and destination matches ID source
    wire load_use;
    assign load_use = exe_mem_read &
                      ((exe_rd == id_rn) | (exe_rd == id_rm));

    assign stall_if = load_use;
    assign stall_ii = load_use;

endmodule
