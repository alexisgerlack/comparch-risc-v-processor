module controller_fsm(
    input  logic       clk, reset,
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       instruction_illegal,
    input  logic       eq, lt, ltu,
    output logic       pc_write,
    output logic       pc_update,
    output logic       branch,
    output logic       branch_taken,
    output logic [1:0] pc_sel,
    output logic       ir_write,
    output logic       mem_write,
    output logic       reg_write,
    output logic [1:0] wb_sel,
    output logic [1:0] a_sel,
    output logic [1:0] b_sel,
    output logic [1:0] alu_op_type,
    output logic       old_pc_we,
    output logic       pc4_we,
    output logic       alu_out_we,
    output logic       data_we,
    output logic       halted,
    output logic [4:0] out_state
);
/*
controller_fsm tells the dataflow which registers to enable and updates the control signals. 
It does this by changing between the states. It always starts with S_FETCH_ADDR It is connected to the dataflow through top
Inputs:
    clk - clock
    reset - reset fsm
    opcode - 7-bit opcode retrieved from instruction
    funct3 - 3-bit funct3 retreieved from instruction
    instruction_illegal - unsupported inputs to modules to halt fsm
    eq - from alu if a and b are equivelent
    lt - from alu if signed a is less than b
    ltu - from alu if unsigned a is less than b
Outputs:
    pc_write - enables pc changes
    pc_update - refreshes pc
    branch - branch type flag
    branch_taken - single-bit flag telling you whether or not the branch will be taken. sent to the mux
    pc_sel - pcwrite in the book - controls what program counter is next(pc+4, jal/branch, jalr) goes to next_pc_mux
    mem_write - flag enable memory write
    reg_write - flag enable write
    ir_write - flag enable instruction save to register
    wb_sel - resultSrc in the book - control signal wb_mux
    a_sel - ALUSrcA in the book - control signal alu mux
    b_sel - ALUSrcB in the book - control signal alu mux
    alu_op_type - ALUOp in the book - this goes to the alu_decoder and gives it info on if it should force add, sub or normally decode
    halted - single-bit flag indiating it reached unsupported instruction state
    REGISTER ENABLES
    old_pc_we - enable old pc save to register
    pc4_we - enable pc4 save to register
    alu_out_we - enable save alu result to register
    data_we - enable save data to register
*/
    //opcodes
    localparam logic [6:0] LOAD      = 7'b0000011;
    localparam logic [6:0] OP_IMM    = 7'b0010011;
    localparam logic [6:0] JALR      = 7'b1100111;
    localparam logic [6:0] AUIPC     = 7'b0010111;
    localparam logic [6:0] LUI       = 7'b0110111;
    localparam logic [6:0] STORE     = 7'b0100011;
    localparam logic [6:0] JAL       = 7'b1101111;
    localparam logic [6:0] BRANCH    = 7'b1100011;
    localparam logic [6:0] R         = 7'b0110011;
    localparam logic [6:0] MISC_MEM  = 7'b0001111; // FENCE is a no-op in this single-hart, unbuffered design

    //wb_mux
    localparam logic [1:0] WB_ALU    = 2'd0;
    localparam logic [1:0] WB_MEM    = 2'd1;
    localparam logic [1:0] WB_PC4    = 2'd2;

    //alu_op_type options
    localparam logic [1:0] ALUOP_ADD = 2'b00;
    localparam logic [1:0] ALUOP_SUB = 2'b01;
    localparam logic [1:0] ALUOP_R   = 2'b10;
    localparam logic [1:0] ALUOP_I   = 2'b11;

    //alu_mux a input
    localparam logic [1:0] A_RS1     = 2'd0;
    localparam logic [1:0] A_PC      = 2'd1;
    localparam logic [1:0] A_ZERO    = 2'd2;
    localparam logic [1:0] A_OLDPC   = 2'd3;
    //alu_mux b input
    localparam logic [1:0] B_RS2     = 2'd0;
    localparam logic [1:0] B_IMM     = 2'd1;
    localparam logic [1:0] B_FOUR    = 2'd2;

    // next-pc mux
    localparam logic [1:0] PC4       = 2'd0;
    localparam logic [1:0] PC_BR     = 2'd1;
    localparam logic [1:0] PC_JALR   = 2'd2;

    //cycles
    typedef enum logic [4:0] {
        S_FETCH_ADDR, S_FETCH_IR, S_FETCH_PC,
        S_DECODE, S_MEM_ADDR, S_MEM_READ, S_MEM_CAPTURE,
        S_MEM_WB, S_MEM_STORE, S_EXEC_R, S_EXEC_I, S_ALU_WB,
        S_BRANCH, S_JAL, S_JALR_EXEC, S_JALR_UPDATE,
        S_LUI, S_AUIPC, S_HALT
    } state_t;

    state_t state = S_FETCH_ADDR;
    state_t next_state;

    //this always_ff block incraments our cycle to the next or to the beginning
    always_ff @(posedge clk) begin
        if(reset) begin
            state <= S_FETCH_ADDR;
        end else begin
            state <= next_state;
        end
    end

    //this is the main fsm block. it details what happens in each cycle
    always_comb begin
        // block-local copies: computed freely, then each real output is written exactly once
        logic l_pc_write, l_pc_update, l_branch, l_branch_taken, l_old_pc_we, l_pc4_we, l_alu_out_we, l_data_we, l_halted, l_ir_write, l_mem_write, l_reg_write;
        logic [1:0] l_pc_sel, l_wb_sel, l_a_sel, l_b_sel, l_alu_op_type;
        state_t l_next_state;
        logic [4:0] l_out_state;
        //setting defaults
        l_next_state = state;
        l_out_state = state;

        l_pc_write           = 1'b0;
        l_pc_update          = 1'b0;
        l_branch             = 1'b0;
        l_branch_taken       = 1'b0;
        l_old_pc_we          = 1'b0;
        l_pc4_we             = 1'b0;
        l_alu_out_we         = 1'b0;
        l_data_we            = 1'b0;
        l_halted             = 1'b0;
        l_ir_write           = 1'b0;
        l_mem_write          = 1'b0;
        l_reg_write          = 1'b0;
        l_pc_sel             = PC4; //pc is the pc + 4
        l_wb_sel             = WB_ALU; //writeback alu result
        l_a_sel              = A_RS1;
        l_b_sel              = B_IMM;
        l_alu_op_type        = ALUOP_ADD;

        case(state)
            S_FETCH_ADDR: begin
                //this means on every first cycle calculate pc4 and read instruction at pc
                l_old_pc_we  = 1'b1;
                l_pc4_we     = 1'b1;
                l_a_sel      = A_PC;
                l_b_sel      = B_FOUR;
                l_next_state = S_FETCH_IR;
            end
            S_FETCH_IR: begin
                //latching the instruction to the instruction register
                l_ir_write   = 1'b1;
                l_next_state = S_FETCH_PC;
            end
            S_FETCH_PC: begin
                //advance pc tp pc4
                l_pc_update  = 1'b1;
                l_pc_sel     = PC4;
                l_next_state = S_DECODE;

            end
            S_DECODE: begin
                if ((opcode == BRANCH) || (opcode == JAL)) begin
                    l_alu_out_we  = 1'b1;
                    l_a_sel       = A_OLDPC;
                    l_b_sel       = B_IMM;
                    l_alu_op_type = ALUOP_ADD;
                end
                if(instruction_illegal) begin
                    l_next_state  = S_HALT;
                end else begin
                    case(opcode)
                        R:          l_next_state = S_EXEC_R;
                        OP_IMM:     l_next_state = S_EXEC_I;
                        LOAD,STORE: l_next_state = S_MEM_ADDR;
                        BRANCH:     l_next_state = S_BRANCH;
                        JAL:        l_next_state = S_JAL;
                        JALR:       l_next_state = S_JALR_EXEC;
                        LUI:        l_next_state = S_LUI;
                        AUIPC:      l_next_state = S_AUIPC;
                        MISC_MEM:   l_next_state = S_FETCH_ADDR;

                        default:    l_next_state = S_HALT;
                    endcase
                end

            end
            S_MEM_ADDR: begin
                l_alu_out_we  = 1'b1;
                l_a_sel       = A_RS1;
                l_b_sel       = B_IMM;
                l_alu_op_type = ALUOP_ADD;
                l_next_state  = state_t'((opcode == LOAD) ? S_MEM_READ : S_MEM_STORE);
            end
            S_MEM_READ: begin
                l_next_state  = S_MEM_CAPTURE;
            end
            S_MEM_CAPTURE: begin
                l_data_we     = 1'b1;
                l_next_state  = S_MEM_WB;
            end
            S_MEM_WB: begin
                l_reg_write   = 1'b1;
                l_wb_sel      = WB_MEM;
                l_next_state  = S_FETCH_ADDR;
            end
            S_MEM_STORE: begin
                l_mem_write   = 1'b1;
                l_next_state  = S_FETCH_ADDR;
            end
            S_EXEC_R: begin
                l_alu_out_we  = 1'b1;
                l_a_sel       = A_RS1;
                l_b_sel       = B_RS2;
                l_alu_op_type = ALUOP_R;
                l_next_state  = S_ALU_WB;
            end
            S_EXEC_I: begin
                l_alu_out_we  = 1'b1;
                l_a_sel       = A_RS1;
                l_b_sel       = B_IMM;
                l_alu_op_type = ALUOP_I;
                l_next_state  = S_ALU_WB;
            end
            S_ALU_WB: begin
                l_reg_write   = 1'b1;
                l_wb_sel      = WB_ALU;
                l_next_state  = S_FETCH_ADDR;
            end
            S_BRANCH: begin
                l_branch      = 1'b1;
                l_a_sel       = A_RS1;
                l_b_sel       = B_RS2;
                l_alu_op_type = ALUOP_SUB;

                case(funct3)
                    3'b000:  l_branch_taken = eq;   // BEQ
                    3'b001:  l_branch_taken = !eq;   // BNE
                    3'b010:  l_branch_taken = 1'b0;
                    3'b011:  l_branch_taken = 1'b0;
                    3'b100:  l_branch_taken = lt;   // BLT
                    3'b101:  l_branch_taken = !lt;   // BGE
                    3'b110:  l_branch_taken = ltu;  // BLTU
                    3'b111:  l_branch_taken = !ltu;  // BGEU

                    default: l_branch_taken = 1'b0;
                endcase

                if(l_branch_taken)
                    l_pc_sel    = PC_BR;

                l_next_state    = S_FETCH_ADDR;
            end
            S_JAL: begin
                l_reg_write     = 1'b1;
                l_pc_update     = 1'b1;
                l_pc_sel        = PC_BR;
                l_wb_sel        = WB_PC4;
                l_next_state    = S_FETCH_ADDR;
            end
            S_JALR_EXEC: begin
                l_alu_out_we    = 1'b1;
                l_a_sel         = A_RS1;
                l_b_sel         = B_IMM;
                l_alu_op_type   = ALUOP_ADD;
                l_next_state    = S_JALR_UPDATE;

            end
            S_JALR_UPDATE: begin
                l_reg_write     = 1'b1;
                l_pc_update     = 1'b1;
                l_pc_sel        = PC_JALR;
                l_wb_sel        = WB_PC4;
                l_next_state    = S_FETCH_ADDR;

            end
            S_LUI: begin
                l_alu_out_we    = 1'b1;
                l_a_sel         = A_ZERO;
                l_b_sel         = B_IMM;
                l_alu_op_type   = ALUOP_ADD;
                l_next_state    = S_ALU_WB;
            end
            S_AUIPC: begin
                l_alu_out_we    = 1'b1;
                l_a_sel         = A_OLDPC;
                l_b_sel         = B_IMM;
                l_alu_op_type   = ALUOP_ADD;
                l_next_state    = S_ALU_WB;
            end
            S_HALT: begin
                l_halted        = 1'b1;
                l_next_state    = S_HALT;
            end
            default: begin
                l_halted        = 1'b1;
                l_next_state    = S_HALT;
            end
        endcase

        l_pc_write              = l_pc_update | (l_branch & l_branch_taken);

        pc_write = l_pc_write;
        pc_update = l_pc_update;
        branch = l_branch;
        branch_taken = l_branch_taken;
        old_pc_we = l_old_pc_we;
        pc4_we = l_pc4_we;
        alu_out_we = l_alu_out_we;
        data_we = l_data_we;
        halted = l_halted;
        ir_write = l_ir_write;
        mem_write = l_mem_write;
        reg_write = l_reg_write;
        pc_sel = l_pc_sel;
        wb_sel = l_wb_sel;
        a_sel = l_a_sel;
        b_sel = l_b_sel;
        alu_op_type = l_alu_op_type;
        out_state = l_out_state;
        next_state = l_next_state;
    end

endmodule
