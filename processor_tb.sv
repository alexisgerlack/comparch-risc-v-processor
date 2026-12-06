`timescale 10ns/10ns
`include "top.sv"

module processor_tb;

    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B, mem_write;
    logic [4:0] state;
    logic[31:0] pc, instr;


    top u0 (
        .clk            (clk),
        .LED            (LED),
        .RGB_R          (RGB_R),
        .RGB_G          (RGB_G),
        .RGB_B          (RGB_B)
    );

    defparam u0.memory_inst.CLK_FREQ = 2_000_000;

    initial begin
        $dumpfile("processor.vcd");
        $dumpvars(0, RGB_B, RGB_G, RGB_R, LED, u0.state, u0.pc, u0.instruction, u0.mem_write,
             u0.memory_inst.millis, u0.memory_inst.millis_counter,
             u0.memory_inst.dmem_data_value,
             u0.memory_inst.dmem_address,
             u0.regfile_inst.registers[26],
             u0.regfile_inst.registers[30]);
        #50_000_000
        $finish;
    end

    always begin
        #25
        clk = ~clk;
    end
    always @(u0.memory_inst.leds) begin
    $display("%0t ns  leds = %h  (R=%0d G=%0d B=%0d LED=%0d)", $time*10,
             u0.memory_inst.leds,
             u0.memory_inst.leds[23:16], u0.memory_inst.leds[15:8],
             u0.memory_inst.leds[7:0],   u0.memory_inst.leds[31:24]);
    end

    initial begin
    #49_000_000;   // just before $finish
    $display("pc=%h instr=%h state=%0d halted=%b millis=%0d",
             u0.pc, u0.instruction, u0.state, u0.halted,
             u0.memory_inst.millis);
    end

endmodule
