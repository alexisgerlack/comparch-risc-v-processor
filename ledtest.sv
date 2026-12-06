`default_nettype none

// ledtest.sv
//
// Board bring-up diagnostic. NO processor, no memory, no assembly -- just a
// counter that lights exactly one pin at a time for ~0.75 s each, in a fixed
// order, then repeats:
//
//   step 0: nothing driven on   (all four pins HIGH)
//   step 1: LED    (pin 42)
//   step 2: RGB_R  (pin 41, as iceBlinkPico.pcf names it)
//   step 3: RGB_G  (pin 40)
//   step 4: RGB_B  (pin 39)
//
// Watching which physical LED lights in which step answers three things that
// the processor build cannot distinguish:
//   - polarity: if every LED is lit during step 0, the pins are NOT active low
//   - pin -> colour mapping: whether pcf's RGB_R/G/B names match the real LEDs
//   - whether the clock, the bitstream and the flashing flow work at all
module fpga_top (
    input  logic clk,
    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B
);

    localparam int STEP_TICKS = 9_000_000;   // 12 MHz -> 0.75 s

    logic [23:0] count = '0;
    logic [2:0]  step  = '0;

    always_ff @(posedge clk) begin
        if (count == STEP_TICKS - 1) begin
            count <= '0;
            step  <= (step == 3'd4) ? 3'd0 : step + 3'd1;
        end
        else begin
            count <= count + 24'd1;
        end
    end

    logic on_led, on_r, on_g, on_b;

    always_comb begin
        on_led = 1'b0;
        on_r   = 1'b0;
        on_g   = 1'b0;
        on_b   = 1'b0;
        case (step)
            3'd1:    on_led = 1'b1;
            3'd2:    on_r   = 1'b1;
            3'd3:    on_g   = 1'b1;
            3'd4:    on_b   = 1'b1;
            default: ;   // step 0: all off
        endcase
    end

    // iceBlinkPico's LEDs are active low (see hsv_pwm.sv:55 from MP2).
    assign LED   = ~on_led;
    assign RGB_R = ~on_r;
    assign RGB_G = ~on_g;
    assign RGB_B = ~on_b;

endmodule
