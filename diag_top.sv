`default_nettype none
`include "top.sv"

// diag_top.sv
//This file removes use of some io pins. It was needed in order to make the processor run on the board
// Same wrapper as fpga_top.sv, but boots memory/diag.s instead of the real
// program. Built to diag.bin so it can be flashed and compared without
// rebuilding or overwriting fpga_top.bin.
module fpga_top (
    input  logic clk,
    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B
);

    logic [4:0]  state_unused;
    logic        mem_write_out_unused;
    logic [31:0] pc_out_unused;
    logic [31:0] instr_out_unused;

    top #(
        .IMEM_INIT_FILE_PREFIX ("memory/diag")
    ) top_inst (
        .clk           (clk),
        .LED           (LED),
        .RGB_R         (RGB_R),
        .RGB_G         (RGB_G),
        .RGB_B         (RGB_B),
        .state         (state_unused),
        .mem_write_out (mem_write_out_unused),
        .pc_out        (pc_out_unused),
        .instr_out     (instr_out_unused)
    );

endmodule
