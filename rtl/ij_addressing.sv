`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module ij_addressing (
    input logic clk,
    input logic resetn,
    
    input logic [1:0] comp_type,
    
    input logic count_enable,

    input logic block_done,

    output logic [2:0] i,
    output logic [3:0] j
);

IJ_ADDRESSING_state_type IJ_ADDR_state;
IJ_ADDRESSING_state_type IJ_ADDR_next_state;

logic Y_comp;

logic [2:0] i_next;
logic [3:0] j_next;

logic [3:0] max_col;

assign Y_comp = comp_type == 2'd0;
assign max_col = Y_comp ? 4'd15 : 4'd7;

always_comb begin
    IJ_ADDR_next_state = IJ_ADDR_state;
    i_next = i;
    j_next = j;
    
    if(count_enable) begin
        case(IJ_ADDR_state)

        IJ_ADDR_IDLE: begin
            i_next = 3'd0;
            j_next = 4'd0;
            
            if(Y_comp) begin
                i_next = i + 3'd1;

                IJ_ADDR_next_state = IJ_ADDR_SOUTH_LEFT_COL;
            end else begin
                j_next = j + 4'd1;

                IJ_ADDR_next_state = IJ_ADDR_EAST_TOP_ROW;
            end
        end

        IJ_ADDR_EAST_TOP_ROW: begin
            i_next = i + 3'd1;
            j_next = j - 4'd1;

            IJ_ADDR_next_state = IJ_ADDR_SOUTHWEST;
        end 
        
        IJ_ADDR_SOUTHWEST: begin
            if(i == 3'd7) begin
                j_next = j + 4'd1;

                IJ_ADDR_next_state = IJ_ADDR_EAST_BOT_ROW;
            end else if(j == 4'd0) begin
                i_next = i + 3'd1;

                IJ_ADDR_next_state = IJ_ADDR_SOUTH_LEFT_COL;
            end else begin
                i_next = i + 3'd1;
                j_next = j - 4'd1;

                IJ_ADDR_next_state = IJ_ADDR_SOUTHWEST;
            end
        end

        IJ_ADDR_SOUTH_LEFT_COL, IJ_ADDR_EAST_BOT_ROW: begin
            i_next = i - 3'd1;
            j_next = j + 4'd1;

            IJ_ADDR_next_state = IJ_ADDR_NORTHEAST;
        end
        
        IJ_ADDR_NORTHEAST: begin
            if(j == max_col) begin
                i_next = i + 3'd1;

                IJ_ADDR_next_state = IJ_ADDR_SOUTH_RIGHT_COL;
            end else if(i == 3'd0) begin
                j_next = j + 4'd1;

                IJ_ADDR_next_state = IJ_ADDR_EAST_TOP_ROW;                
            end else begin            
                i_next = i - 3'd1;
                j_next = j + 4'd1;

                IJ_ADDR_next_state = IJ_ADDR_NORTHEAST;
            end 
        end

        IJ_ADDR_SOUTH_RIGHT_COL: begin
            i_next = i + 3'd1;
            j_next = j - 4'd1;

            IJ_ADDR_next_state = IJ_ADDR_SOUTHWEST;
        end

        default: begin
            IJ_ADDR_next_state = IJ_ADDR_IDLE;
            i_next = i;
            j_next = j;
        end
        
        endcase 
    end

    if(block_done) begin
        i_next = 3'd0;
        j_next = 4'd0;

        IJ_ADDR_next_state = IJ_ADDR_IDLE;
    end
end

always_ff @(posedge clk or negedge resetn) begin
    if(!resetn) begin
        i <= 3'd0;
        j <= 4'd0;

        IJ_ADDR_state <= IJ_ADDR_IDLE;
    end else begin
        i <= i_next;
        j <= j_next;
        
        IJ_ADDR_state <= IJ_ADDR_next_state;
    end
end

endmodule
