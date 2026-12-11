`timescale 10ns/10ns
`include "top.sv"

module processor_tb;

    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B, mem_write_out;
    logic [4:0] state;
    logic [31:0] pc_out, instr_out;
    /*
    processor testbench file
    */


    top u0 (
        .clk            (clk),
        .LED            (LED),
        .RGB_R          (RGB_R),
        .RGB_G          (RGB_G),
        .RGB_B          (RGB_B),
        .state          (state),
        .mem_write_out (mem_write_out),
        .pc_out (pc_out),
        .instr_out (instr_out)
    );

    initial begin
        $dumpfile("processor.vcd");
        $dumpvars(1, processor_tb);
        #1_000_000
        $finish;
    end

    always begin
        #4
        clk = ~clk;
    end

endmodule
