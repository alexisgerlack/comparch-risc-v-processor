`include "register_en.sv"

module fetch (
    input logic clk,
    input logic rst,          // synchronous power-on reset; loads pc with 0x1000, clears the IR

    input logic [31:0]   next_pc,
    input logic          pc_en, //when to load pc

    input logic [31:0]   imem_data_out, //instruction from memory.sv
    input logic          ir_en, //when to latch imem_data_out into the instruction register

    output logic [31:0]  pc,
    output logic [31:0]  imem_address, //drives memory.sv's imem_address input which equals pc
    output logic [31:0]  instruction
);
    /*
    fetch advances the program counter when commanded
    Inputs:
        clk - clock
        rst - synchronous power-on reset; forces pc back to its 0x1000 init
        next_pc - the upcoming program counter
        pc_en - load flag for the pc
        imem_data_out - instruction from memory
        ir_en - latch flag to save to instruction register
    Outputs:
        pc - current program counter
        imem_address - instruction address
        instruction - 32-bit instruction retrieved from memory
    */
    //holds the current address, loads next_pc only when pc_en is asserted
    //inits to 0x1000 which is  memory.sv base address. That init is applied by
    //rst, not by the declaration initializer: iCE40 FFs have no power-up-value
    //bit, so synth_ice40 drops a non-zero init and the PC would come up at 0 --
    //outside imem's 0x1000-0x1FFF window, so every fetch returns 0x00000000,
    //an illegal opcode, and the FSM latches into S_HALT forever.
    register_en #(.WIDTH(32), .INIT(32'h00001000)) pc_reg (
        .clk            (clk),
        .rst            (rst),
        .en             (pc_en),
        .d              (next_pc),
        .q              (pc)
    );


    assign imem_address = pc;

    //captures whatever memory.sv returns only on ir_en's edge since the memory read takes 1 cycle longer than driving the address does
    register_en #(.WIDTH(32), .INIT(32'd0)) ir_reg (
        .clk            (clk),
        .rst            (rst),
        .en             (ir_en),
        .d              (imem_data_out),
        .q              (instruction)
    );

endmodule
