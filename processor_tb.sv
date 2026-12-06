`timescale 10ns/10ns
`include "top.sv"

module processor_tb;
    logic clk = 0;
    logic RGB_B, RGB_G, RGB_R, LED;
    localparam int PWM_INTERVAL = 256;
    int  cnt = 0, lo_r = 0, lo_g = 0, lo_b = 0;
    real duty_r, duty_g, duty_b;       // measured from the pins
    real expect_r, expect_g, expect_b; // computed from the leds register

    top u0 (
        .clk            (clk),
        .LED            (LED),
        .RGB_R          (RGB_R),
        .RGB_G          (RGB_G),
        .RGB_B          (RGB_B)
    );

    logic changed = 0;
    always @(u0.memory_inst.leds) changed = 1;

    always @(posedge clk) begin
        if (!RGB_R) lo_r++;
        if (!RGB_G) lo_g++;
        if (!RGB_B) lo_b++;
        cnt++;
        if (cnt == PWM_INTERVAL) begin
            if (!changed) begin
                duty_r = 100.0 * lo_r / PWM_INTERVAL;
                duty_g = 100.0 * lo_g / PWM_INTERVAL;
                duty_b = 100.0 * lo_b / PWM_INTERVAL;
                expect_r = 100.0 * u0.memory_inst.leds[23:16] / PWM_INTERVAL;
                expect_g = 100.0 * u0.memory_inst.leds[15:8]  / PWM_INTERVAL;
                expect_b = 100.0 * u0.memory_inst.leds[7:0]   / PWM_INTERVAL;
                if (duty_r != expect_r || duty_g != expect_g || duty_b != expect_b)
                    $display("%0t REAL MISMATCH", $time*10);
            end
            changed = 0;
            cnt = 0; lo_r = 0; lo_g = 0; lo_b = 0;
        end
    end

    defparam u0.memory_inst.CLK_FREQ = 2_000_000;

    initial begin
        $dumpfile("processor.vcd");
        $dumpvars(0, duty_r, duty_g, duty_b, expect_b, expect_g, expect_r, RGB_B, RGB_G, RGB_R, LED, u0.state, u0.pc, u0.instruction, u0.mem_write,
             u0.memory_inst.millis, u0.memory_inst.millis_counter,
             u0.memory_inst.dmem_data_value,
             u0.memory_inst.dmem_address,
             u0.regfile_inst.registers[26],
             u0.regfile_inst.registers[30]);
        #49_000_000;
        $display("pc=%h instr=%h state=%0d halted=%b millis=%0d",
                u0.pc, u0.instruction, u0.state, u0.halted,
                u0.memory_inst.millis);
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

endmodule
