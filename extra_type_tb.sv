`timescale 10ns/10ns
`include "top.sv"

// Tests xor, and, srl, sra, bne, bge, bgeu, and sh using rv32i_extra.s.
//
//   iverilog -g2012 -o sim_extra extra_tb.sv && vvp sim_extra
module extra_type_tb;
    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B;
    int errors = 0;

    top u0 (.clk(clk), .LED(LED), .RGB_R(RGB_R), .RGB_G(RGB_G), .RGB_B(RGB_B));

    defparam u0.memory_inst.IMEM_INIT_FILE_PREFIX = "memory/rv32i_extra";

    always #25 clk = ~clk;

    task check(input string name, input [31:0] got, input [31:0] expected);
        if (got !== expected) begin
            errors++;
            $display("FAIL %-8s got %h  expected %h", name, got, expected);
        end else
            $display("pass %-8s %h", name, got);
    endtask

    initial begin
        repeat (5000) @(posedge clk);
        $display("FAIL: timeout, pc=%h", u0.pc);
        $finish;
    end

    initial begin
        $dumpfile("extra_type_tb.vcd");
        $dumpvars(0, extra_type_tb);

        wait (u0.pc == 32'h1084 && u0.state == 0);

        check("xor",  u0.regfile_inst.registers[3],  32'h00000006);  // 1100 ^ 1010
        check("and",  u0.regfile_inst.registers[4],  32'h00000008);  // 1100 & 1010
        check("srl",  u0.regfile_inst.registers[7],  32'h08000000);  // 0x80000000 >> 4, zero fill
        check("sra",  u0.regfile_inst.registers[8],  32'hf8000000);  // 0x80000000 >> 4, sign fill

        check("taken",     u0.regfile_inst.registers[10], 32'h00000007);

        check("not taken", u0.regfile_inst.registers[11], 32'h00000007);

        check("sh",   u0.regfile_inst.registers[14], 32'hcdef0123);

        if (errors == 0) $display("ALL PASS");
        else             $display("%0d FAILED", errors);
        $finish;
    end
endmodule
