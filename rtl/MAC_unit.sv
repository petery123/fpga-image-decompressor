`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module MAC_unit (
    input logic [31:0] mult_op_1,
    input logic [31:0] mult_op_2,
    input logic [31:0] add_op,
    output logic [31:0] result
);

    logic [63:0] mult_result_long;

    assign mult_result_long = mult_op_1 * mult_op_2;
    assign result = mult_result_long[31:0] + add_op;

endmodule