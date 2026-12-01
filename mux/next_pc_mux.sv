module next_pc_mux(
    input  logic [31:0] pc_four,
    input  logic [31:0] pc_jalr,
    input  logic [31:0] pc_branch,
    input  logic [1:0]  pc_sel,
    output logic [31:0] next_pc,
    output logic        illegal
);
    /*
    next_pc_mux assigns the next pc. it determines if it is a branch, jal, jalr, or other and then assigns the proper value to next_pc
    Inputs:
        NEXT_PC OPTIONS
        pc_four -   32-bit current pc plus four. determined by the alu in a previous cycle
        pc_jalr -   32-bit pc if it is jalr -- alu_out with 0th bit cleared
        pc_branch - 32-bit pc if a jump or branch was made.
        INSTRUCTION INPUTS
        pc_sel -    2-bit mux control.
    Outputs:
        next_pc -   32-bit program counter for next cycle
        illegal -   illegal flag. halts program
    */

    //pc cases
    localparam logic [1:0] PC4     = 2'd0;
    localparam logic [1:0] PC_BR   = 2'd1;
    localparam logic [1:0] PC_JALR = 2'd2;


    //assigning next_pc
    always_comb begin
        illegal = 1'b0;
        case(pc_sel)
            PC4:     next_pc       = pc_four;
            PC_BR:   next_pc       = pc_branch;
            PC_JALR: next_pc       = pc_jalr;

            default: begin
                next_pc            = pc_four;
                illegal            = 1'b1;
            end
        endcase
    end
endmodule
