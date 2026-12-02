module imm_gen(
    input logic  [31:0] instruction,
    input logic  [2:0]  imm_struct,
    output logic [31:0] imm
);
    /*
    imm_gen generates the immediate for the type inputted.
    Inputs:
        instruction - 32-bit current instruction
        imm_struct - 3-bit instruction type
    Output:
        imm - 32-bit immediate formmated in accordance with imm_struct
    */
    //immediate types
    localparam logic [2:0] IMM_I = 3'd0;
    localparam logic [2:0] IMM_S = 3'd1;
    localparam logic [2:0] IMM_B = 3'd2;
    localparam logic [2:0] IMM_U = 3'd3;
    localparam logic [2:0] IMM_J = 3'd4;
    //here we are using an always * instead of an always ff to avoid warnings and have a clear log
    always @(*) begin
        case(imm_struct)
            IMM_I:imm = {{20{instruction[31]}},  instruction[31:20]};
            IMM_S:imm = {{20{instruction[31]}},  instruction[31:25], instruction[11:7]};
            IMM_B:imm = {{19{instruction[31]}},  instruction[31],    instruction[7],instruction[30:25],
            instruction[11:8], 1'b0};
            IMM_U:imm = {instruction[31:12],     12'b0};
            IMM_J:imm = {{11{instruction[31]}},  instruction[31],    instruction[19:12],
            instruction[20], instruction[30:21], 1'b0};

            default: imm = 32'b0;
        endcase
    end
    endmodule
