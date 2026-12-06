module instruction_decoder(
    input  logic [6:0] opcode,
    output logic [2:0] imm_sel,
    output logic       illegal
    /*
    instruction_decoder is a stateless module. it taken an opcode and determines the immediate type
    Input:
        opcode - 7-bit opcode retireieved from instruction.
    Outputs:
        imm_sel - 3 bit immediate select, control signal for the immediate generator
        ILLEGAL
        illegal - single bit value telling us if the instruction is valid.
    */
);
    //case constants for immediate
    localparam logic [2:0] IMM_I  = 3'd0;
    localparam logic [2:0] IMM_S  = 3'd1;
    localparam logic [2:0] IMM_B  = 3'd2;
    localparam logic [2:0] IMM_U  = 3'd3;
    localparam logic [2:0] IMM_J  = 3'd4;

    //opcodes
    localparam logic [6:0] LOAD   = 7'b0000011;
    localparam logic [6:0] OP_IMM = 7'b0010011;
    localparam logic [6:0] JALR   = 7'b1100111;
    localparam logic [6:0] AUIPC  = 7'b0010111;
    localparam logic [6:0] LUI    = 7'b0110111;
    localparam logic [6:0] STORE  = 7'b0100011;
    localparam logic [6:0] JAL    = 7'b1101111;
    localparam logic [6:0] BRANCH = 7'b1100011;
    localparam logic [6:0] R      = 7'b0110011;
    localparam logic [6:0] MISC_MEM = 7'b0001111; // FENCE

    //immediate seleect generator
    always_comb begin
        imm_sel = IMM_I;
        illegal = 1'b0;

        case (opcode)
            //R type doesnt have an immediate, but to prevent an illegal flag we make it IMM_I
            LOAD, OP_IMM, JALR, R, MISC_MEM: imm_sel = IMM_I;
            STORE:                 imm_sel = IMM_S;
            BRANCH:                imm_sel = IMM_B;
            LUI, AUIPC:            imm_sel = IMM_U;
            JAL:                   imm_sel = IMM_J;

            default:               illegal = 1'b1;
        endcase
    end
endmodule
