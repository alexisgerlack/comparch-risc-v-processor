module controller(
    input  logic [2:0] cycle,
    input  logic [31:0] pc_four, //jal jalr
    input  logic [31:0] mem_rd_data,
    input  logic [31:0] alu_result,
    output logic wb,
    output logic mem_write, reg_write, a_sel, b_sel, wb_sel
);
/*
contoller does
Inputs:
    cycle: current cycle computed on last cycle
Outputs:
    mem_write - 
    reg_write - 
    a_sel - ALUSrcA in the book - control signal alu mux
    b_sel - ALUSrcB in the book - control signal alu mux
    wb_sel - resultSrc in the book - control signal wb_mux
    pc_write - pcwrite in the book

*/
    //current cycle
    logic [2:0] next_cycle;
    //cycles



    //main fsm computing next cycle
    always_comb begin
        case(cycle)
        endcase
    end

endmodule
