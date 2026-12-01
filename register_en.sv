// register_en.sv
//
// A generic W-bit register with a load enable and a parameterizable
// power-up value. This is the single reusable building block behind both
// the PC register and the instruction register (IR) in the CPU datapath:
// - en=0: holds its current value, ignoring d, forever.
// - en=1: on the next rising clock edge, loads d.

module register_en #(
    parameter int   WIDTH            = 32,                  // how many bits wide this register is
    parameter logic [WIDTH-1:0] INIT = '0      // its power-up / initial value
)(
    input  logic             clk,              // shared clock
    input  logic             en,               // load enable: 1 = capture d at the next edge
    input  logic [WIDTH-1:0] d,                // data input (the mux's "new value" side)
    output logic [WIDTH-1:0] q                 // current stored value (the mux's "hold" side, fed back)
);

    logic [WIDTH-1:0] stored = INIT;           // the actual flip-flops; power up holding INIT

    always_ff @(posedge clk) begin             // only changes at a clock's rising edge
        if (en) begin                          // the enable-mux: only update if told to
            stored <= d;                       // load the new value
        end                                     // (no else: omitting one is exactly "keep stored's value")
    end                                         // end of always_ff block

    assign q = stored;                          // continuously expose the stored value on q

endmodule
