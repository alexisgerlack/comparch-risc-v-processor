`default_nettype none

module ledtest (
    input  logic clk,
    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B
);
    /*
    Cycles through all off, LED on, Red on, Green on, and blue on.
    Input:
        clk - clock from fpga
    Output:
        LED - on board LED output
        RGB_R - on board RGB LED red channel
        RGB_G - on board RGB LED green channel
        RGB_B - on board RGB LED blue channel
    */

    localparam int STEP_TICKS = 12_000_000;   // 12Mhz so one second per

    logic [23:0] count = '0;
    logic [2:0]  step  = '0;

    //timing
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

    //fsm
    always_comb begin
        //default
        on_led = 1'b0;
        on_r   = 1'b0;
        on_g   = 1'b0;
        on_b   = 1'b0;
        case (step)
            3'd1:    on_led = 1'b1; //led on
            3'd2:    on_r   = 1'b1; // red on
            3'd3:    on_g   = 1'b1; //green on
            3'd4:    on_b   = 1'b1; //blue on
            default: ;//all off
        endcase
    end

    // assignment - active LOW
    assign LED   = ~on_led;
    assign RGB_R = ~on_r;
    assign RGB_G = ~on_g;
    assign RGB_B = ~on_b;

endmodule
