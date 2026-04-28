# =============================================================
# SDC Constraints File
# Design  : PLD_top_integrated
# Tool    : Cadence Genus (Synthesis) / Innovus (P&R)
# =============================================================
# This SDC file defines the timing constraints for the PLD_top_integrated design.
#
# ASHISH RAJPUT - 2024-06-01
# MIT MANIPAL, INDIA
# MTECH MICROELECTRONICS - VLSI DESIGN
# -------------------------------------------------------------
# 1. CLOCK DEFINITION
#    Clock period = 10 ns  (100 MHz)
#    Matches testbench: always #5 clk = ~clk
# -------------------------------------------------------------
create_clock -name clk \
             -period 10.0 \
             -waveform {0 5} \
             [get_ports clk]

# Clock uncertainty (setup + hold skew budget)
set_clock_uncertainty -setup 0.15 [get_clocks clk]
set_clock_uncertainty -hold  0.05 [get_clocks clk]

# Clock transition (drive slew at source)
set_clock_transition 0.10 [get_clocks clk]

# -------------------------------------------------------------
# 2. CLOCK LATENCY
# -------------------------------------------------------------
set_clock_latency -source 0.20 [get_clocks clk]
set_clock_latency        0.30 [get_clocks clk]

# -------------------------------------------------------------
# 3. INPUT DELAYS
#    Assume inputs arrive 2 ns after the active clock edge
# -------------------------------------------------------------
set_input_delay -max 2.0 -clock clk [get_ports {A[*] B[*] Bin reset}]
set_input_delay -min 0.5 -clock clk [get_ports {A[*] B[*] Bin reset}]

# -------------------------------------------------------------
# 4. OUTPUT DELAYS
#    Outputs must be valid 2 ns before the next clock edge
# -------------------------------------------------------------
set_output_delay -max 2.0 -clock clk [get_ports {gray_out[*] comp_out[*] sub_out[*] ring_out[*]}]
set_output_delay -min 0.5 -clock clk [get_ports {gray_out[*] comp_out[*] sub_out[*] ring_out[*]}]

# -------------------------------------------------------------
# 5. INPUT/OUTPUT DRIVE & LOAD
# -------------------------------------------------------------
# Drive strength on all inputs (assuming typical flip-flop drive)
set_driving_cell -lib_cell BUFX4 -pin Z [get_ports {A[*] B[*] Bin reset clk}]

# Output load (10 fF standard load)
set_load 0.010 [get_ports {gray_out[*] comp_out[*] sub_out[*] ring_out[*]}]

# -------------------------------------------------------------
# 6. FALSE PATHS
#    Reset is asynchronous — no setup/hold timing required
# -------------------------------------------------------------
set_false_path -from [get_ports reset]

# -------------------------------------------------------------
# 7. MAX TRANSITION & MAX CAPACITANCE
# -------------------------------------------------------------
set_max_transition 0.5 [current_design]
set_max_capacitance 0.2 [current_design]

# -------------------------------------------------------------
# 8. OPERATING CONDITIONS (adjust to match your liberty file)
# -------------------------------------------------------------
# set_operating_conditions -max WCCOM -library <your_lib>

# -------------------------------------------------------------
# End of SDC
# -------------------------------------------------------------
