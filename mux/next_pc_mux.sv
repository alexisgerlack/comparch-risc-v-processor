module next_pc_mux(
    input  logic [31:0] pc_four,
    input  logic [31:0] pc_jalr,
    input  logic [31:0] pc_branch,
    input  logic [2:0] funct3,
    input logic is_b, is_jal, is_jalr,
    input logic eq, lt, ltu,
    output logic [31:0] next_pc
);
    /*
    next_pc_mux assigns the next pc. it determines if it is a branch, jal, jalr, or other and then assigns the proper value to next_pc
    Inputs:
        NEXT_PC OPTIONS
        pc_four - 32-bit current pc plus four. determined by the alu in a previous cycle
        pc_jalr - 32-bit pc if it is jalr
        pc_branch - 32 bit pc if a jump or branch was made.
        INSTRUCTION INPUTS
        funct3 - 3-bit funct3 retreieved from instruction in decode
        is_b - single bit flag whether the instruction type is b
        is_jal - single bit flag saying whether the instruction is jal
        is_jalr - single bit flag saying whether the instruction is jalr
        COMPARISON FLAGS
        eq - whether the a and b operand are equal
        lt - whether the signed a is less than the b operand
        ltu - whether the unsigned a is less than the b operand
    Output:
        next_pc - 32-bit program counter for next cycle
    */
    logic is_branch;

    //determining if the branch is true
    always_comb begin
        is_branch = 0;
        case(funct3)
            000: is_branch = eq; //beq
            001: is_branch = !eq; //bne
            100: is_branch = lt; //blt
            101: is_branch = !lt; //bge
            110: is_branch = ltu; //bltu
            111: is_branch = !ltu; //bgeu
            default: is_branch = 0;
        endcase
    end

    //assigning next_pc
    always_comb begin
        if (is_branch && is_b) begin
            //if it is a branch and the branch is true
            next_pc = pc_branch;
        end else if (is_jal) begin
            //if it is jal
            next_pc = pc_branch;
        end else if (is_jalr) begin
            //if it is jalr
            next_pc = pc_jalr;
        end else begin
            //default to normal
            next_pc = pc_four;
        end
    end
endmodule
