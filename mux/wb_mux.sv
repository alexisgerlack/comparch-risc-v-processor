module wb_mux(
    input  logic [1:0] wb_sel,
    input  logic [31:0] pc_four, //jal jalr
    input  logic [31:0] mem_rd_data,
    input  logic [31:0] alu_result,
    output logic [31:0] wb,
    output logic illegal
);
    /*
    wb_mux assigns the writeback. This is what value goes back into the register file
    Inputs:
        wb_sel - 2-bit write-back select determined by the decoder
        pc_four - 32-bit program counter plus four. used by jal and jalr
        mem_rd_data - 32-bit the value returned by data memory for load
        alu_result - 32-bit value calculated from the alu. used in arithemetic, logical, lui, and auipc
    Outputs:
        wb - 32-bit value to be returned to register
        illegal - boolean illegal flag
    */
    localparam logic [1:0] WB_ALU = 2'd0;
    localparam logic [1:0] WB_MEM = 2'd1;
    localparam logic [1:0] WB_PC4 = 2'd2;

    always_comb begin
        illegal = 0;
        case(wb_sel)
            WB_ALU: wb = alu_result;
            WB_MEM: wb = mem_rd_data;
            WB_PC4: wb = pc_four;
            default: begin
            illegal = 1;
            wb = alu_result;
            end
        endcase
    end

endmodule
