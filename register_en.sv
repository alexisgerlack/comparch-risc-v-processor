// register_en.sv
//


module register_en #(
    parameter int   WIDTH            = 32,     // reg len
    parameter logic [WIDTH-1:0] INIT = '0      // init val
)(
    input  logic             clk,
    input  logic             rst,
    input  logic             en,
    input  logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] q
);
    /*
    register_en is a generic W-bit register with a load enable. reusable across registers
    Inputs:
        clk - clock 12Mhz
        rst - loads INIT over d.
        en - register enable. when true holds its current value, ignoring d. when false on the next rising clock edge, loads d.
        d - 32 bit data input
    Output:
        q - current stored value
*/

    //the flip flops
    logic [WIDTH-1:0] stored = INIT;
    // reset works even if enable is false
    always_ff @(posedge clk) begin
        if (rst) begin
            stored <= INIT;
        end
        else if (en) begin// the enable-mux: only update if told to
            stored <= d;// load the new value
        end
    end

    //q assignment
    assign q = stored;

endmodule
