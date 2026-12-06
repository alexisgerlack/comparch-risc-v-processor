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

// top.sv
//
// Top-level RV32I multicycle processor. This module owns no control logic
// of its own -- it is pure structural wiring that connects controller_fsm's
// decisions to the rest of the datapath, plus the handful of registers
// (old_pc, pc4, alu_out, data) that the shared, reused-every-state ALU and
// data memory need in order for a value computed in one FSM state to still
// be readable several states later.
//
// Everything downstream of fetch is combinational and gets re-evaluated
// every cycle; only six things in this whole design actually hold state
// across a clock edge: pc and instruction (both inside fetch.sv),
// old_pc/pc4/alu_out/data (instantiated here), and regfile's 32 general
// purpose registers. Every one of those is a register_en instance (or,
// for regfile, 32 of them behind a decoder) gated by exactly one FSM
// output, pulsed for exactly the one cycle its value is worth keeping.
//
// Datapath, in the order it's wired below:
//   fetch            -- holds pc + the latched instruction register
//   instruction_decoder + imm_gen -- opcode -> imm_sel -> imm
//   controller_fsm   -- the only state in the design; drives every
//                        mux-select and register-enable signal below
//   regfile          -- rs1/rs2 reads, rd write
//   old_pc/pc4/alu_out/data register_en instances -- see each one's
//                        comment below for which FSM state latches it
//   alu_mux + alu_decoder + alu -- the single shared ALU and its operand
//                        mux/op decoder, reused by every instruction type
//   memory           -- unified imem/dmem + LED/RGB PWM peripherals
//   next_pc_mux      -- picks pc+4 / branch target / JALR target
//   wb_mux           -- picks the regfile write_data: ALU result / loaded
//                        data / pc+4 (JAL/JALR link value)
//
// Ports:
//   clk   - shared clock for every clocked element in the design
//   LED   - active-LOW pin drive for the user LED (iceBlinkPico wires the
//           LEDs to 3V3, so a pin must be pulled low to light one). The
//           memory.sv peripheral emits active-high PWM, so each channel is
//           inverted on the way out; see the assigns at the bottom.
//   RGB_R - active-low pin drive for the red channel of the RGB LED
//   RGB_G - active-low pin drive for the green channel of the RGB LED
//   RGB_B - active-low pin drive for the blue channel of the RGB LED
module top #(
    // Which assembled program to load into instruction memory. Overridable so
    // a diagnostic bitstream (see diag_top.sv) can boot a different program
    // without touching the real build.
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
// Fetch: PC + IR registers
    logic [31:0] pc;             // current instruction's address; held steady by fetch.sv until pc_en pulses
    logic [31:0] imem_address;   // == pc; the address actually driven into memory's instruction port
    logic [31:0] instruction;    // the latched instruction register (IR); frozen for this instruction's whole lifetime
    logic [31:0] next_pc;        // candidate value for pc, chosen by next_pc_mux below; only captured when pc_en pulses
    logic        pc_en;          // one-cycle pulse (= controller_fsm.pc_write) that loads next_pc into pc
    logic        ir_en;          // one-cycle pulse (= controller_fsm.ir_write) that loads imem_data_out into instruction
    logic [31:0] imem_data_out;  // raw word memory returns for whatever address imem_address was driven to last cycle

    //control signals
    logic        pc_write, pc_update, branch, branch_taken;
    logic        ir_write, mem_write, reg_write, halted;
    logic        old_pc_we, pc4_we, alu_out_we, data_we;
    logic        instruction_illegal;
    logic [1:0]  pc_sel, wb_sel, a_sel, b_sel, alu_op_type;

    // Instruction field slices -- plain wires, no module needed.
    logic [6:0] opcode;
    logic [2:0] funct3;
    logic       funct7;
    logic [4:0] rs1_addr, rs2_addr, rd_addr;

    // Immediate select + generation
    logic [2:0]  imm_sel;         // which immediate encoding (I/S/B/U/J) this opcode uses
    logic [31:0] imm;             // the sign/zero-extended 32-bit immediate, decoded per imm_sel
    logic        imm_sel_illegal; // opcode didn't match any known format

    // Register file
    logic [31:0] read_data1, read_data2; // rs1's / rs2's current value, combinational (no clock needed to read)
    logic [31:0] write_data;

    logic [31:0] old_pc;  // this instruction's pc, captured before fetch advances it to pc+4 (branch/JAL/AUIPC base)
    logic [31:0] pc4;     // pc+4: the default next pc, and the JAL/JALR link value written back to rd
    logic [31:0] alu_out; // the shared ALU's result, latched at whichever state needs it kept around
    logic [31:0] data;    // the word memory returned for a load, latched once the registered read is valid

    //ALU
    logic [31:0] alu_a, alu_b;   // operands alu_mux selected this cycle, per a_sel/b_sel
    logic [31:0] alu_result;     // live ALU output -- only meaningful the one cycle it's latched into pc4/alu_out
    logic        eq, lt, ltu;    // a==b, signed a<b, unsigned a<b -- reused directly by controller_fsm for branches
    logic [3:0]  alu_op;         // which operation alu.sv performs, decoded by alu_decoder from alu_op_type/funct3/funct7
    logic        alu_mux_illegal, alu_decoder_illegal; // invalid a_sel/b_sel, or unrecognized funct3 for R/I-type

    logic [31:0] dmem_data_out; // data memory's registered read result; valid one cycle after dmem_address changes

    // Raw active-high PWM straight out of memory.sv's peripheral, before the
    // active-low inversion that the board's LED wiring requires.
    logic pwm_led, pwm_red, pwm_green, pwm_blue;

    logic [31:0] pc_jalr;        // alu_out with bit 0 forced to 0, per the JALR spec
    logic        next_pc_illegal; // pc_sel didn't match PC4/PC_BR/PC_JALR

    logic wb_mux_illegal; // wb_sel didn't match WB_ALU/WB_MEM/WB_PC4

    // ------------------------------------------------------------------
    // Power-on reset.
    //
    // This is the one piece of state in the design that is allowed to rely
    // on iCE40's power-up behaviour, because it relies on the behaviour the
    // hardware actually has: every logic-cell FF comes out of configuration
    // holding 0. So por_count starts at 0, counts up, and sticks at its max;
    // rst is high for the first 15 clocks after configuration and low
    // forever after. That gives every register_en a real, synthesizable
    // chance to load its INIT -- which matters for the PC (0x1000), whose
    // declaration-time init is dropped by synth_ice40.
    // ------------------------------------------------------------------
    logic [3:0] por_count = 4'd0;
    logic       rst;

    always_ff @(posedge clk) begin
        if (por_count != 4'hF) begin
            por_count <= por_count + 4'd1;
        end
    end

    assign rst = (por_count != 4'hF);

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

    instruction_decoder instruction_decoder_inst (
        .opcode  (opcode),
        .imm_sel (imm_sel),
        .illegal (imm_sel_illegal)
    );

    imm_gen imm_gen_inst (
        .instruction (instruction),
        .imm_struct  (imm_sel),
        .imm         (imm)
    );

    // NOTE: memory.sv's `reset` output is hardwired to 1'b1 (see
    // memory.sv:427) -- it is not a usable reset pulse, so it stays
    // unconnected. The FSM instead gets the local power-on reset above,
    // which parks it in S_FETCH_ADDR for the first 15 clocks and then
    // releases, so it starts its first fetch from the same edge the PC
    // becomes 0x1000.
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

    // ------------------------------------------------------------------
    // Pipeline registers that fetch.sv doesn't already provide: the
    // pre-advance PC (branch/JAL/AUIPC base), pc+4 (link value / default
    // next PC), the shared ALU's latched result, and the latched load
    // value. Each is a generic register_en instance gated by the FSM.
    // ------------------------------------------------------------------

    register_en #(.WIDTH(32)) old_pc_reg (
        .clk (clk),
        .rst (rst),
        .en  (old_pc_we),
        .d   (pc),
        .q   (old_pc)
    );

    register_en #(.WIDTH(32)) pc4_reg (
        .clk (clk),
        .rst (rst),
        .en  (pc4_we),
        .d   (alu_result),
        .q   (pc4)
    );

    register_en #(.WIDTH(32)) alu_out_reg (
        .clk (clk),
        .rst (rst),
        .en  (alu_out_we),
        .d   (alu_result),
        .q   (alu_out)
    );

    register_en #(.WIDTH(32)) data_reg (
        .clk (clk),
        .rst (rst),
        .en  (data_we),
        .d   (dmem_data_out),
        .q   (data)
    );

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

    alu_decoder alu_decoder_inst (
        .alu_op_type (alu_op_type),
        .funct3      (funct3),
        .funct7      (funct7),
        .alu_op      (alu_op),
        .illegal     (alu_decoder_illegal)
    );

    alu alu_inst (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .result (alu_result),
        .eq     (eq),
        .lt     (lt),
        .ltu    (ltu)
    );

    // ------------------------------------------------------------------
    // Data memory + peripherals
    //
    // dmem_address/dmem_data_in read from the *latched* alu_out/read_data2,
    // not the live alu_a/alu_b/alu_result wires -- by the time a load or
    // store actually reaches the memory, the shared ALU has moved on to
    // computing something else for a later state.
    // ------------------------------------------------------------------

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

    // The iceBlinkPico's user LED and RGB LED are both active low: their
    // anodes sit on 3V3 and the FPGA pin is the cathode side, so driving a
    // pin high turns that LED OFF and driving it low turns it fully ON.
    // memory.sv's PWM outputs are active high (1 = "on" for that duty-cycle
    // fraction), so every channel gets inverted here. Without this, a leds
    // register of 0 -- its power-up value, and what it stays at if the
    // program never reaches its `sw` -- drives all four pins low and lights
    // every LED at full brightness.
    assign LED   = ~pwm_led;
    assign RGB_R = ~pwm_red;
    assign RGB_G = ~pwm_green;
    assign RGB_B = ~pwm_blue;

    // ------------------------------------------------------------------
    // Instantiates the pre-built mux/next_pc_mux.sv module -- no mux
    // logic lives in top.sv itself, this just wires its inputs/output.
    // pc_jalr clears bit 0 of the ALU's rs1+imm result per the JALR spec;
    // pc_branch is the same latched alu_out used for both the branch
    // target and JAL target, since only one of S_BRANCH/S_JAL is ever
    // active when it's read.
    // ------------------------------------------------------------------

    assign pc_jalr = {alu_out[31:1], 1'b0};

    next_pc_mux next_pc_mux_inst (
        .pc_four    (pc4),
        .pc_jalr    (pc_jalr),
        .pc_branch  (alu_out),
        .pc_sel     (pc_sel),
        .next_pc    (next_pc),
        .illegal    (next_pc_illegal)
    );


// Instantiates the pre-built mux/wb_mux.sv module -- picks regfile's
// write_data from {alu_out, data, pc4} per wb_sel; no mux logic here.

    wb_mux wb_mux_inst (
        .wb_sel       (wb_sel),
        .pc_four      (pc4),
        .mem_rd_data  (data),
        .alu_result   (alu_out),
        .wb           (write_data),
        .illegal      (wb_mux_illegal)
    );

    // Catches opcodes outside our supported instruction set.
    assign instruction_illegal = imm_sel_illegal;
    assign mem_write_out = mem_write;
    assign instr_out = instruction;
    assign pc_out = pc;

endmodule
