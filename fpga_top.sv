`default_nettype none
`include "top.sv"

// fpga_top.sv
//
// Synthesis-only wrapper around top.sv for the physical iceBlinkPico board.
// top.sv's debug ports (state, mem_write_out, pc_out, instr_out) add up to
// 70 I/O bits, far more than the UP5K SG48 package's 39 usable GPIOs, so
// they can't be brought out to real pins. This wrapper leaves them
// dangling internally and exposes only the pins iceBlinkPico.pcf
// constrains: clk in, LED + RGB_R/G/B out.
module fpga_top (
    input  logic clk,
    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B
);

    logic [4:0]  state_unused;
    logic mem_write_out_unused;
    logic [31:0] pc_out_unused;
    logic [31:0] instr_out_unused;

    top top_inst (
        .clk (clk),
        .LED (LED),
        .RGB_R (RGB_R),
        .RGB_G (RGB_G),
        .RGB_B (RGB_B),
        .state (state_unused),
        .mem_write_out (mem_write_out_unused),
        .pc_out (pc_out_unused),
        .instr_out (instr_out_unused)
    );

endmodule
