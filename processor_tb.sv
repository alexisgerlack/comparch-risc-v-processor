`timescale 10ns/10ns
`include "top.sv"

module processor_tb;

    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B;


    top u0 (
        .clk            (clk),
        .LED            (LED),
        .RGB_R          (RGB_R),
        .RGB_G          (RGB_G),
        .RGB_B          (RGB_B)
    );

    initial begin
        $dumpfile("processor.vcd");
        $dumpvars(1, processor_tb.LED, processor_tb.RGB_R, processor_tb.RGB_G, processor_tb.RGB_B);
        #600_000_000
        $finish;
    end

    always begin
        #4
        clk = ~clk;
    end

endmodule

