ARM10 – 6 Stage Pipelined RISC Processor
Overview

This project presents the design, implementation, and physical realization of an ARM10-based 6-stage pipelined RISC processor. The architecture is derived from the research work titled “Simulation and Analysis of 6-stage pipelined RISC processor” and implemented using a full VLSI flow including RTL design, synthesis, place-and-route, and physical verification.

The processor is a 32-bit RISC architecture supporting ARM, Thumb, and DSP instruction sets, optimized for high throughput, low power, and efficient area utilization using pipelining and parallel execution.

Key Features
6-stage pipeline architecture
32-bit RISC processor design
Support for ARM and Thumb instruction sets
Superscalar pipeline capability
Hazard detection and handling
Branch prediction unit
Separate instruction and data paths
Full physical design (GDSII generated)
Clean DRC and timing closure achieved
LVS comparison attempted (license limitation observed)
Pipeline Architecture

The processor is divided into the following 6 pipeline stages:

Instruction Fetch (IF)
Instruction Issue (II)
Instruction Decode + Register Read (ID)
Execute (EXE)
Memory Access (MEM)
Write Back (WB)

Pipeline Functionality
IF Stage: Fetches instructions and performs early branch prediction.
II Stage: Handles instruction scheduling and issue logic.
ID Stage: Decodes instructions and checks hazards.
EXE Stage: Performs ALU, shift, multiply, and logical operations.
MEM Stage: Handles load/store operations.
WB Stage: Writes results back to register file.

This staged execution enables parallel processing of multiple instructions, improving throughput significantly .

Processor Architecture
Core Components
Integer Unit (ALU + Multiplier + Barrel Shifter)
Instruction Cache (32 KB)
Data Cache (32 KB)
Write Buffer (8-entry)
Memory Management Unit (MMU with TLBs)
Branch Prediction Unit
Coprocessor Interface
AMBA Bus Interface
Special Features
Dual cache architecture for parallel instruction/data access
TLB lock mechanism for real-time performance
Branch prediction to reduce pipeline stalls
Support for floating-point operations via coprocessor
Instruction Set Architecture

The processor supports:

Data Processing Instructions
ADD, SUB, ADC, SBC, RSB, RSC
Logical and bitwise operations
Branch Instructions
B (Branch)
BL (Branch with Link)
BX (Branch Exchange)
Load/Store Instructions
LDR, STR, LDM, STM
Byte and halfword operations
Special Instructions
SWI (Software Interrupt)
Coprocessor instructions
Hazard Handling

Pipeline hazards are addressed as follows:

Structural Hazards
Resolved using separate instruction and data paths
Data Hazards
RAW, WAR, WAW dependencies handled via pipeline control
Control Hazards
Branch prediction unit minimizes pipeline flushes
Interrupts and Operating Modes
Interrupt Types
Reset
Undefined Instruction
Software Interrupt
Prefetch Abort
Data Abort
IRQ / FIQ

Processor Modes
User
System
Supervisor
Abort
Undefined
IRQ
FIQ
Design Flow
RTL Design
Implemented in Verilog HDL
Synthesis
Tool: Cadence Genus
Cell count: ~5509 standard cells
Total cell area: ~47579 µm²
Place and Route
Tool: Cadence Innovus
Achieved routing with 0% congestion overflow
Timing Analysis
Setup Timing
WNS: ~0.010 ns
No violating paths
Hold Timing
WNS: ~0.013–0.014 ns
No violations

This indicates successful timing closure.

Physical Verification
DRC (Design Rule Check)
Status: Clean
Total violations: 0
LVS (Layout vs Schematic)
Status: Mismatch (due to license issue)
Error observed: License failure for PVS LVS engine

Important note:

Extraction is clean
LVS mismatch is not due to design error but tool limitation
Power Analysis

Total Power Breakdown:

Component	Contribution
Registers	~62.67%
Logic	~33.46%
Clock	~3.87%

Total Power:

~5.43 mW (approx)

Observation:

Majority power consumed by sequential elements (registers)
Performance Metrics
Maximum Frequency: ~295 MHz (from reference model)
Pipeline improves throughput significantly over non-pipelined design
Achieves better performance compared to MIPS-based designs in study
GDSII Output
Final GDS file generated successfully
Layout includes full standard cell placement and routing
Suitable for fabrication (post LVS validation)
Tools Used
Verilog HDL (RTL Design)
Cadence Genus (Synthesis)
Cadence Innovus (P&R)
Cadence PVS (DRC/LVS)
Xilinx tools for simulation

Thankyou For You Time :}