module alu_decoder(
    input  logic [1:0] alu_op_type,
    input  logic [2:0] funct3,
    input  logic       funct7,
    output logic [3:0] alu_op,
    output logic       illegal
    /*
    decode is a stateless module. It takes an instruction and outputs all neccessary information to perform the function instructed.
    After computing this we should not need to access the instruction again
    Input:
        alu_op_type - 2-digit operation info. this tells us whether to force add or subtract or to continue decoding R or I
        funct3 - 3-digit info on operation
        funct7 - single significant bit from funct7 gives info on what operation
    Outputs:
        alu_op - four digit alu opcode. this should come from the controller fsm
        ILLEGAL
        illegal - single bit value telling us if the instruction is valid.
    */
);
    //alu_op_type options
    localparam logic [1:0] ALUOP_ADD = 2'b00;
    localparam logic [1:0] ALUOP_SUB = 2'b01;
    localparam logic [1:0] ALUOP_R   = 2'b10;
    localparam logic [1:0] ALUOP_I   = 2'b11;

    //case constants for alu operations
    localparam logic [3:0] ALU_ADD   = 4'd0;
    localparam logic [3:0] ALU_SUB   = 4'd1;
    localparam logic [3:0] ALU_SLL   = 4'd2;
    localparam logic [3:0] ALU_SLT   = 4'd3;
    localparam logic [3:0] ALU_SLTU  = 4'd4;
    localparam logic [3:0] ALU_XOR   = 4'd5;
    localparam logic [3:0] ALU_SRL   = 4'd6;
    localparam logic [3:0] ALU_SRA   = 4'd7;
    localparam logic [3:0] ALU_OR    = 4'd8;
    localparam logic [3:0] ALU_AND   = 4'd9;

    //alu op code
    always_comb begin
        alu_op = ALU_ADD;
        illegal = 1'b0;

        case(alu_op_type)
            ALUOP_ADD: alu_op        = ALU_ADD;
            ALUOP_SUB: alu_op        = ALU_SUB;
            ALUOP_R, ALUOP_I: begin
                case (funct3)
                    3'b000: alu_op   = (alu_op_type == ALUOP_R && funct7) ? ALU_SUB : ALU_ADD;
                    3'b001: alu_op   = ALU_SLL;
                    3'b010: alu_op   = ALU_SLT;
                    3'b011: alu_op   = ALU_SLTU;
                    3'b100: alu_op   = ALU_XOR;
                    3'b101: alu_op   = funct7 ? ALU_SRA : ALU_SRL;
                    3'b110: alu_op   = ALU_OR;
                    3'b111: alu_op   = ALU_AND;

                    default: begin
                        alu_op       = ALU_ADD;
                        illegal      = 1'b1;
                    end
                endcase
            end
        endcase
    end

endmodule
