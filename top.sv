`default_nettype none
`include "memory.sv"
`include "fetch.sv"
`include "regfile.sv"
`include "imm_gen.sv"
`include "alu.sv"
`include "control/instruction_decoder.sv"
`include "control/alu_decoder.sv"
`include "control/controller_fsm.sv"
`include "mux/alu_mux.sv"
`include "mux/next_pc_mux.sv"
`include "mux/wb_mux.sv"

module top #(
    parameter IMEM_INIT_FILE_PREFIX = "memory/rv32i_test"
)(
    input  logic clk,
    output logic LED,
    output logic RGB_R,
    output logic RGB_G,
    output logic RGB_B,
    output logic [4:0] state,
    output logic mem_write_out,
    output logic [31:0] pc_out,
    output logic [31:0] instr_out
);
/*
top assembles all logic into one file. This creates all of the dataflows
Input:
    clk - clock
Ouputs:
    LED - on-board LED pin
    RGB_R - on-board red RGB channel
    RGB_G - on-board green RGB channel
    RGB_B - on-board blue RGB channel
    state - 5-bit state code
    mem_write_out - write enable
    pc_out - next pc
    instr_out - next instruction
*/
// Fetch: PC + IR registers
    logic [31:0] pc;             // current instruction's address
    logic [31:0] imem_address;   //the address actually driven into memory
    logic [31:0] instruction;    //the instruction register
    logic [31:0] next_pc;        //candidate value for pc, chosen by next_pc_mux
    logic        pc_en;          //pc load enable. switches pc to next_pc
    logic        ir_en;          //instruction register. loads imem_data_out into instruction
    logic [31:0] imem_data_out;  //data output

    //control signals
    logic        pc_write, pc_update, branch, branch_taken;
    logic        ir_write, mem_write, reg_write, halted;
    logic        old_pc_we, pc4_we, alu_out_we, data_we;
    logic        instruction_illegal;
    logic [1:0]  pc_sel, wb_sel, a_sel, b_sel, alu_op_type;

    // Instruction
    logic [6:0] opcode;
    logic [2:0] funct3;
    logic       funct7;
    logic [4:0] rs1_addr, rs2_addr, rd_addr;

    //immediate
    logic [2:0]  imm_sel;         // which immediate encoding this opcode uses
    logic [31:0] imm;             // the sign/zero-extended 32-bit immediate, decoded per imm_sel
    logic        imm_sel_illegal; // opcode didn't match any known format

    // register file
    logic [31:0] read_data1, read_data2;
    logic [31:0] write_data;

    logic [31:0] old_pc;  //this instruction's pc, captured before fetch advances it
    logic [31:0] pc4;     // pc+4: the default next pc
    logic [31:0] alu_out; //the ALU's result
    logic [31:0] data;    //the word memory returned

    //ALU
    logic [31:0] alu_a, alu_b;   //first and second alu operands
    logic [31:0] alu_result;     //alu output
    logic        eq, lt, ltu;    //a/b comparison flag. equal to, less than, less than unsigned
    logic [3:0]  alu_op;         // which operation alu.sv performs
    logic        alu_mux_illegal, alu_decoder_illegal; // invalid input

    logic [31:0] dmem_data_out;

    // Raw active-high PWM
    logic pwm_led, pwm_red, pwm_green, pwm_blue;

    logic [31:0] pc_jalr;
    logic        next_pc_illegal;

    logic wb_mux_illegal;

    logic [3:0] por_count = 4'd0;
    logic       rst;

    always_ff @(posedge clk) begin
        if (por_count != 4'hF) begin
            por_count <= por_count + 4'd1;
        end
    end

    assign rst = (por_count != 4'hF);

    //fetch is always the first state
    fetch fetch_inst (
        .clk            (clk),
        .rst            (rst),
        .next_pc        (next_pc),
        .pc_en          (pc_en),
        .imem_data_out  (imem_data_out),
        .ir_en          (ir_en),
        .pc             (pc),
        .imem_address   (imem_address),
        .instruction    (instruction)
    );

    assign opcode    = instruction[6:0];
    assign funct3    = instruction[14:12];
    assign funct7    = instruction[30];
    assign rs1_addr  = instruction[19:15];
    assign rs2_addr  = instruction[24:20];
    assign rd_addr   = instruction[11:7];

    //stateless. takes opcode, determines imm type
    instruction_decoder instruction_decoder_inst (
        .opcode  (opcode),
        .imm_sel (imm_sel),
        .illegal (imm_sel_illegal)
    );

    //stateless. takes instruction and imm type to get the immediate
    imm_gen imm_gen_inst (
        .instruction (instruction),
        .imm_struct  (imm_sel),
        .imm         (imm)
    );

    //controller determines all flags
    controller_fsm controller_fsm_inst (
        .clk                  (clk),
        .reset                (rst),
        .opcode               (opcode),
        .funct3               (funct3),
        .instruction_illegal  (instruction_illegal),
        .eq                   (eq),
        .lt                   (lt),
        .ltu                  (ltu),
        .pc_write             (pc_write),
        .pc_update            (pc_update),
        .branch               (branch),
        .branch_taken         (branch_taken),
        .pc_sel               (pc_sel),
        .ir_write             (ir_write),
        .mem_write            (mem_write),
        .reg_write            (reg_write),
        .wb_sel               (wb_sel),
        .a_sel                (a_sel),
        .b_sel                (b_sel),
        .alu_op_type          (alu_op_type),
        .old_pc_we            (old_pc_we),
        .pc4_we               (pc4_we),
        .alu_out_we           (alu_out_we),
        .data_we              (data_we),
        .halted               (halted),
        .out_state                (state)
    );

    assign pc_en = pc_write;
    assign ir_en = ir_write;             // value wb_mux selects to commit into rd when reg_write pulses

    //initializes all registers
    regfile regfile_inst (
        .clk         (clk),
        .rs1         (rs1_addr),
        .rs2         (rs2_addr),
        .rd          (rd_addr),
        .write_data  (write_data),
        .write_en    (reg_write),
        .read_data1  (read_data1),
        .read_data2  (read_data2)
    );

    //pc register enables using generic register module
    register_en #(.WIDTH(32)) old_pc_reg (
        .clk (clk),
        .rst (rst),
        .en  (old_pc_we),
        .d   (pc),
        .q   (old_pc)
    );

    //pc4 register enables using generic register module
    register_en #(.WIDTH(32)) pc4_reg (
        .clk (clk),
        .rst (rst),
        .en  (pc4_we),
        .d   (alu_result),
        .q   (pc4)
    );

    //alu_out_reg register enables using generic register module
    register_en #(.WIDTH(32)) alu_out_reg (
        .clk (clk),
        .rst (rst),
        .en  (alu_out_we),
        .d   (alu_result),
        .q   (alu_out)
    );

    //data_reg register enables using generic register module
    register_en #(.WIDTH(32)) data_reg (
        .clk (clk),
        .rst (rst),
        .en  (data_we),
        .d   (dmem_data_out),
        .q   (data)
    );

    //alu_mux instance to compute necesary functions
    alu_mux alu_mux_inst (
        .a_sel     (a_sel),
        .b_sel     (b_sel),
        .pc        (pc),
        .old_pc    (old_pc),
        .rs1_data  (read_data1),
        .rs2_data  (read_data2),
        .imm       (imm),
        .a         (alu_a),
        .b         (alu_b),
        .illegal   (alu_mux_illegal)
    );

    //alu_deccoder to decode to alu_op
    alu_decoder alu_decoder_inst (
        .alu_op_type (alu_op_type),
        .funct3      (funct3),
        .funct7      (funct7),
        .alu_op      (alu_op),
        .illegal     (alu_decoder_illegal)
    );

    //alu instance
    alu alu_inst (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .result (alu_result),
        .eq     (eq),
        .lt     (lt),
        .ltu    (ltu)
    );

    //memory instnace
    memory #(
        .IMEM_INIT_FILE_PREFIX(IMEM_INIT_FILE_PREFIX)
    )memory_inst(
        .clk            (clk),
        .funct3         (funct3),
        .dmem_wren      (mem_write),
        .dmem_address   (alu_out),
        .dmem_data_in   (read_data2),
        .imem_address   (imem_address),
        .imem_data_out  (imem_data_out),
        .dmem_data_out  (dmem_data_out),
        .reset          (),
        .led            (pwm_led),
        .red            (pwm_red),
        .green          (pwm_green),
        .blue           (pwm_blue)
    );

    //active low pwm
    assign LED   = ~pwm_led;
    assign RGB_R = ~pwm_red;
    assign RGB_G = ~pwm_green;
    assign RGB_B = ~pwm_blue;

    assign pc_jalr = {alu_out[31:1], 1'b0};

    //next_pc_mux instnace
    next_pc_mux next_pc_mux_inst (
        .pc_four    (pc4),
        .pc_jalr    (pc_jalr),
        .pc_branch  (alu_out),
        .pc_sel     (pc_sel),
        .next_pc    (next_pc),
        .illegal    (next_pc_illegal)
    );

    ///wb mux
    wb_mux wb_mux_inst (
        .wb_sel       (wb_sel),
        .pc_four      (pc4),
        .mem_rd_data  (data),
        .alu_result   (alu_out),
        .wb           (write_data),
        .illegal      (wb_mux_illegal)
    );

    //assignment
    assign instruction_illegal = imm_sel_illegal;
    assign mem_write_out = mem_write;
    assign instr_out = instruction;
    assign pc_out = pc;

endmodule
