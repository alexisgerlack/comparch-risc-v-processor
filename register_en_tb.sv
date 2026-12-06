`timescale 10ns/10ns
`include "register_en.sv"

module register_en_tb;

    logic        clk = 0;
    logic        rst = 0;      // held low here; the reset path is exercised by top.sv's POR
    logic        en;
    logic [31:0] d;
    logic [31:0] q_pc;
    logic [31:0] q_ir;

    int errors = 0;

    // Instance 1: behaves like the PC register -- powers up at 0x1000,
    // which is the instruction memory's base address.
    register_en #(.WIDTH(32), .INIT(32'h00001000)) pc_reg (
        .clk (clk),
        .rst (rst),
        .en  (en),
        .d   (d),
        .q   (q_pc)
    );

    // Instance 2: behaves like the instruction register -- powers up at 0,
    // since there's no meaningful "default instruction."
    register_en #(.WIDTH(32), .INIT(32'd0)) ir_reg (
        .clk (clk),
        .rst (rst),
        .en  (en),
        .d   (d),
        .q   (q_ir)
    );

    always begin
        #4
        clk = ~clk;
    end

    task check(input [31:0] actual, input [31:0] expected, input string msg);
        if (actual !== expected) begin
            $display("FAIL: %s (got %h, expected %h)", msg, actual, expected);
            errors = errors + 1;
        end
        else begin
            $display("PASS: %s", msg);
        end
    endtask

    initial begin
        $dumpfile("register_en.vcd");
        $dumpvars(0, register_en_tb);

        en = 1'b0;
        d  = 32'd0;

        // Test 1: each instance's own INIT parameter took effect at power-up.
        #1
        check(q_pc, 32'h00001000, "pc_reg powers up at 0x1000");
        check(q_ir, 32'd0,        "ir_reg powers up at 0");

        // Test 2: with en=0, changing d must NOT change q, even across an edge.
        d = 32'hDEADBEEF;
        @(posedge clk);
        #1
        check(q_pc, 32'h00001000, "pc_reg ignores d while en=0");
        check(q_ir, 32'd0,        "ir_reg ignores d while en=0");

        // Test 3: with en=1, q loads d at the next edge.
        en = 1'b1;
        d  = 32'h00001004;
        @(posedge clk);
        #1
        check(q_pc, 32'h00001004, "pc_reg loads d when en=1");
        check(q_ir, 32'h00001004, "ir_reg loads d when en=1");

        // Test 4: en drops back to 0 -- value must hold even if d keeps changing.
        en = 1'b0;
        d  = 32'hFFFFFFFF;
        @(posedge clk);
        #1
        check(q_pc, 32'h00001004, "pc_reg holds after en drops, ignoring new d");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("%0d TEST(S) FAILED", errors);

        #20
        $finish;
    end

endmodule
