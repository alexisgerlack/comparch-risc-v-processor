`timescale 10ns/10ns
`include "top.sv"

module type_tb;
    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B;
    int errors = 0;

    top u0 (.clk(clk), .LED(LED), .RGB_R(RGB_R), .RGB_G(RGB_G), .RGB_B(RGB_B));

    always #25 clk = ~clk;

    task check(input string name, input [31:0] got, input [31:0] expected);
        if (got !== expected) begin
            errors++;
            $display("FAIL %-8s got %h  expected %h", name, got, expected);
        end else
            $display("pass %-8s %h", name, got);
    endtask

    // Give up if the processor hangs
    initial begin
        repeat (5000) @(posedge clk);
        $display("FAIL: timeout, pc=%h", u0.pc);
        $finish;
    end

    initial begin
        $dumpfile("type_tb.vcd");
        $dumpvars(0, type_tb);

        // state 0 is the fetch state, so this means every earlier instruction has finished
        wait (u0.pc == 32'h1090 && u0.state == 0);

        // upper immediates and ALU ops
        check("lui",   u0.regfile_inst.registers[1],  32'hfedcba98);  // lui + addi
        check("srli",  u0.regfile_inst.registers[2],  32'h0fedcba9);
        check("srai",  u0.regfile_inst.registers[3],  32'hffedcba9);
        check("xori",  u0.regfile_inst.registers[4],  32'h00123456);
        check("addi",  u0.regfile_inst.registers[5],  32'h00000002);
        check("add",   u0.regfile_inst.registers[6],  32'h00123458);
        check("sub",   u0.regfile_inst.registers[7],  32'h00000002);
        check("sll",   u0.regfile_inst.registers[8],  32'h0048d158);
        check("ori",   u0.regfile_inst.registers[9],  32'h0048d15f);
        check("auipc", u0.regfile_inst.registers[10], 32'h12346028);  // pc starts at 0x1000
        check("slt",   u0.regfile_inst.registers[11], 32'h00000001);
        check("sltu",  u0.regfile_inst.registers[12], 32'h00000000);

        // jumps and branches
        check("jal",   u0.regfile_inst.registers[13], 32'h00001038);  // link address
        check("jalr",  u0.regfile_inst.registers[14], 32'h00001060);  // link address
        check("loop",  u0.regfile_inst.registers[15], 32'h00000000);  // beq/jal countdown from 10
        check("jal2",  u0.regfile_inst.registers[16], 32'h00001048);

        // stores then loads (to the LED register)
        check("addi",  u0.regfile_inst.registers[17], 32'h000000c0);
        check("lw",    u0.regfile_inst.registers[18], 32'hc0c0c0c0);
        check("lh",    u0.regfile_inst.registers[20], 32'hffffc0c0);
        check("lhu",   u0.regfile_inst.registers[21], 32'h0000c0c0);
        check("lb",    u0.regfile_inst.registers[22], 32'hffffffc0);
        check("lbu",   u0.regfile_inst.registers[23], 32'h000000c0);

        if (errors == 0) $display("ALL PASS");
        else             $display("%0d FAILED", errors);
        $finish;
    end
endmodule
