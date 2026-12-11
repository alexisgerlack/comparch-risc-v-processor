`timescale 10ns/10ns
`include "regfile.sv"

module regfile_tb;

    logic        clk = 0;
    logic [4:0]  rs1, rs2, rd;
    logic [31:0] write_data;
    logic        write_en;
    logic [31:0] read_data1, read_data2;

    int errors = 0;

    //instancing the register
    regfile u0 (
        .clk        (clk), //clock
        .rs1        (rs1),
        .rs2        (rs2),
        .rd         (rd),
        .write_data (write_data),
        .write_en   (write_en),
        .read_data1 (read_data1),
        .read_data2 (read_data2)
    );

    always begin
        #4
        clk = ~clk;
    end

    //checking the output we got versus the expected output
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
        $dumpfile("regfile.vcd");
        $dumpvars(0, regfile_tb);

        // Defaults
        rs1 = 5'd0; rs2 = 5'd0; rd = 5'd0;
        write_data = 32'd0; write_en = 1'b0;

        // Test 1: x0 always reads zero. no writes
        #10
        rs1 = 5'd0; rs2 = 5'd0;
        #1
        check(read_data1, 32'd0, "x0 reads as zero");

        // Test 2: write x1, then read it back.
        @(posedge clk);
        rd = 5'd1; write_data = 32'hAAAA5555; write_en = 1'b1;
        @(posedge clk);
        write_en = 1'b0;
        rs1 = 5'd1;
        #1
        check(read_data1, 32'hAAAA5555, "x1 reads back the write");

        // Test 3: attempt to write x0, verify it's discarded.
        @(posedge clk);
        rd = 5'd0; write_data = 32'hFFFFFFFF; write_en = 1'b1;
        @(posedge clk);
        write_en = 1'b0;
        rs1 = 5'd0;
        #1
        check(read_data1, 32'd0, "writes to x0 are discarded");

        // Test 4: two independent reads in the same cycle.
        @(posedge clk);
        rd = 5'd2; write_data = 32'h12345678; write_en = 1'b1;
        @(posedge clk);
        write_en = 1'b0;
        rs1 = 5'd1; rs2 = 5'd2;
        #1
        check(read_data1, 32'hAAAA5555, "rs1 still reads x1 correctly");
        check(read_data2, 32'h12345678, "rs2 reads x2 independently");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("%0d TEST(S) FAILED", errors);

        #20
        $finish;
    end

endmodule
