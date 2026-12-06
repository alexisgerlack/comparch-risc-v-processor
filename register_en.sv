// register_en.sv
//
// A generic W-bit register with a load enable, a synchronous reset, and a
// parameterizable power-up value. This is the single reusable building block
// behind both the PC register and the instruction register (IR) in the CPU
// datapath:
// - rst=1: on the next rising clock edge, loads INIT (overrides en).
// - en=0:  holds its current value, ignoring d, forever.
// - en=1:  on the next rising clock edge, loads d.
//
// IMPORTANT -- why `rst` exists and `stored = INIT` is not enough:
// the `= INIT` declaration initializer only takes effect in simulation. On
// an iCE40 FPGA the logic-cell flip-flops have no power-up-value bit in the
// bitstream, so synth_ice40 silently DROPS a non-zero init: every FF comes
// out of configuration holding 0, whatever INIT said. That is invisible in
// RTL simulation and fatal on hardware for the PC, whose INIT is 0x1000.
// `rst` makes the init value real by loading it from logic instead, so it
// survives synthesis. Drive it from top.sv's power-on reset.

module register_en #(
    parameter int   WIDTH            = 32,                  // how many bits wide this register is
    parameter logic [WIDTH-1:0] INIT = '0      // its power-up / initial value
)(
    input  logic             clk,              // shared clock
    input  logic             rst,              // synchronous reset: 1 = load INIT at the next edge
    input  logic             en,               // load enable: 1 = capture d at the next edge
    input  logic [WIDTH-1:0] d,                // data input (the mux's "new value" side)
    output logic [WIDTH-1:0] q                 // current stored value (the mux's "hold" side, fed back)
);

    logic [WIDTH-1:0] stored = INIT;           // the actual flip-flops; in SIM only, power up holding INIT

    always_ff @(posedge clk) begin             // only changes at a clock's rising edge
        if (rst) begin                         // reset wins over the enable
            stored <= INIT;                    // synthesizable equivalent of the power-up value
        end
        else if (en) begin                     // the enable-mux: only update if told to
            stored <= d;                       // load the new value
        end                                     // (no else: omitting one is exactly "keep stored's value")
    end                                         // end of always_ff block

    assign q = stored;                          // continuously expose the stored value on q

endmodule
