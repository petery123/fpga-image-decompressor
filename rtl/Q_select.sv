`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module Q_select (
    input logic [2:0] i,
    input logic [3:0] j,

    input logic [1:0] comp_type,
    input logic quant_index,

    output logic [2:0] quant_value
);

logic [4:0] i_plus_j;

assign i_plus_j = i + j;

always_comb begin
    quant_value = 3'd0;

    if(comp_type == 2'd0) begin
        if(quant_index == 1'd0) begin
            if(i_plus_j >= 5'd11)
                quant_value = 3'd5;
            else
                quant_value = 3'd4;
        end else begin
            if(i_plus_j >= 5'd16)
                quant_value = 3'd6;
            else if(i_plus_j >= 5'd5)
                quant_value = 3'd5;
            else
                quant_value = 3'd4;
        end
    end else begin
        if(quant_index == 1'd0) begin
            if(i_plus_j >= 5'd11)
                quant_value = 3'd5;
            else if(i_plus_j >= 5'd7)
                quant_value = 3'd4;
            else
                quant_value = 3'd3;
        end else begin
            if(i_plus_j >= 5'd12)
                quant_value = 3'd6;
            else if(i_plus_j >= 5'd7)
                quant_value = 3'd5;
            else if(i_plus_j >= 5'd3)
                quant_value = 3'd4;
            else
                quant_value = 3'd3;
        end
    end
end

endmodule