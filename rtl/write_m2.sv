`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module write_m2 #(
    parameter Y_BASE_ADDRESS = 18'd0,
    parameter U_BASE_ADDRESS = 18'd18816,
    parameter V_BASE_ADDRESS = 18'd28224,
    parameter BRAM_BASE_ADDRESS_S = 8'd128,
    parameter YUV_INBLOCK_ROW_NUM = 4'd8,
    parameter Y_INBLOCK_COL_NUM = 4'd8,
    parameter UV_INBLOCK_COL_NUM = 4'd4,
    parameter Y_INBLOCK_ROW_DIFF = 8'd112,
    parameter UV_INBLOCK_ROW_DIFF = 8'd56,
    parameter BLOCK_COL_NUM = 4'd14,
    parameter BLOCK_ROW_NUM = 5'd21
) (
    input logic clk,
    input logic resetn,

    input logic write_start,
    output logic write_done,

    input logic [1:0] comp_type,

    input logic [15:0] S_BRAM_read_data,
    output logic [7:0] S_BRAM_address,

    output logic [15:0] SRAM_write_data, 
    output logic [17:0] SRAM_address, 
    output logic SRAM_we_n
);
    WRITE_STATE_type WRITE_state;
    WRITE_STATE_type next_write_state;

    logic final_read;

    logic [15:0] data_buff;

    logic [7:0] bram_addr;
    logic [17:0] sram_addr;
    logic [17:0] sram_base;

    logic [2:0] in_block_row_count; // YUV: 0-7
    logic [15:0] in_block_row_offset; 
    logic [2:0]  in_block_col_offset; // Y: 0-7 U/V: 0-3
    
    logic [3:0] in_block_col_num;
    logic [7:0] in_block_row_diff;
    
    logic [17:0] block_top_left_offset;
    logic [4:0] block_row_count; //0 - 20
    logic [3:0] block_col_count; //0 - 13

    assign in_block_col_num = comp_type == 2'd0 ? Y_INBLOCK_COL_NUM : UV_INBLOCK_COL_NUM;
    assign in_block_row_diff = comp_type == 2'd0 ? Y_INBLOCK_ROW_DIFF : UV_INBLOCK_ROW_DIFF;

    assign final_read = (comp_type == 2'd0 ? (bram_addr == BRAM_BASE_ADDRESS_S + 8'd63) : (bram_addr == BRAM_BASE_ADDRESS_S + 8'd31));

    always_comb begin
        sram_base = Y_BASE_ADDRESS;
        if (comp_type == 2'd1)
            sram_base = U_BASE_ADDRESS;
        else if (comp_type == 2'd2)
            sram_base = V_BASE_ADDRESS;
    end

    always_ff @( posedge clk or negedge resetn) begin
        if (!resetn) begin
            WRITE_state <= WRITE_IDLE;
            sram_addr <= Y_BASE_ADDRESS;
            bram_addr <= BRAM_BASE_ADDRESS_S;
            in_block_row_offset <= 16'd0;
            in_block_col_offset <= 3'd0;
            in_block_row_count <= 3'd0;

            block_col_count <= 4'd0;
            block_row_count <= 5'd0;
            block_top_left_offset <= 18'd0;
            data_buff <= 16'd0;
        end else begin
            WRITE_state <= next_write_state;

            case (WRITE_state)
                WRITE_IDLE: begin
                    bram_addr <= BRAM_BASE_ADDRESS_S;
                    sram_addr <= block_top_left_offset;
                end

                WRITE_INITIAL_READ_0: begin
                    bram_addr <= bram_addr + 1'd1;
                end

                WRITE_INITIAL_READ_1: begin
                    bram_addr <= bram_addr + 1'd1;
                    data_buff <= S_BRAM_read_data;
                end

                WRITE_READ_COMMON_0: begin
                    bram_addr <= bram_addr + 1'd1;
                    data_buff <= {data_buff[7:0], S_BRAM_read_data[7:0]};

                    if (in_block_col_offset < (in_block_col_num - 4'd1)) // not end of col
                        in_block_col_offset <= in_block_col_offset + 3'd1;
                    else begin
                        in_block_col_offset <= 3'd0;
        
                        if (in_block_row_count < YUV_INBLOCK_ROW_NUM) begin // not end of row
                            in_block_row_count <= in_block_row_count + 2'd2;
                            in_block_row_offset <= in_block_row_offset + {7'b0, in_block_row_diff, 1'b0};
                        end   
                    end
                end

                WRITE_READ_COMMON_1: begin
                    bram_addr <= bram_addr + 1'd1;
                    sram_addr <= block_top_left_offset + in_block_row_offset + in_block_col_offset;
                    data_buff <= S_BRAM_read_data;
                end

                WRITE_FINAL_WRITE_0: begin
                    data_buff <= {data_buff[7:0], S_BRAM_read_data[7:0]};
                end

                WRITE_FINAL_WRITE_1: begin
                    in_block_col_offset <= 3'd0;
                    in_block_row_offset <= 16'd0; 
                    
                    if (block_col_count < (BLOCK_COL_NUM - 4'd1)) begin
                        block_col_count <= block_col_count + 4'd1;
                        block_top_left_offset <= block_top_left_offset + {14'b0, in_block_col_num};
                    end else begin
                        block_col_count <= 4'd0;

                        if (block_row_count < (BLOCK_ROW_NUM - 5'd1)) begin
                            block_row_count <= block_row_count + 5'd1;
                            block_top_left_offset <= sram_addr + {10'b0, in_block_row_diff} + 18'd1;
                        end else begin
                            block_row_count <= 5'd0;
                            block_top_left_offset <= 18'd0;
                        end
                    end
                end
            endcase
        end
    end

    always_comb begin
        next_write_state = WRITE_state;

        case (WRITE_state)
            WRITE_IDLE: begin
                if (write_start)
                    next_write_state = WRITE_INITIAL_READ_0;
            end

            WRITE_INITIAL_READ_0: begin
                next_write_state = WRITE_INITIAL_READ_1;
            end

            WRITE_INITIAL_READ_1: begin
                next_write_state = WRITE_READ_COMMON_0;
            end

            WRITE_READ_COMMON_0: begin
                next_write_state = WRITE_READ_COMMON_1;
            end

            WRITE_READ_COMMON_1: begin
                next_write_state = WRITE_READ_COMMON_0;
                if (final_read)
                    next_write_state = WRITE_FINAL_WRITE_0;
            end

            WRITE_FINAL_WRITE_0: begin
                next_write_state = WRITE_FINAL_WRITE_1;
            end

            WRITE_FINAL_WRITE_1: begin
                next_write_state = WRITE_IDLE;
            end

            default: 
                next_write_state = WRITE_IDLE;
        endcase
    end

    always_comb begin
        write_done = 1'b0;
        S_BRAM_address = bram_addr;

        SRAM_we_n = 1'b1;
        SRAM_write_data = 16'd0;
        SRAM_address = 18'd0;

        if (WRITE_state == WRITE_FINAL_WRITE_1) 
            write_done = 1'b1;

        if (WRITE_state == WRITE_READ_COMMON_0 || WRITE_state == WRITE_FINAL_WRITE_0) begin
            SRAM_write_data = {data_buff[15:8], S_BRAM_read_data[15:8]};
            SRAM_address = sram_base + sram_addr;
        end
            
        if (WRITE_state == WRITE_READ_COMMON_1 || WRITE_state == WRITE_FINAL_WRITE_1) begin
            SRAM_write_data = data_buff;
            SRAM_address = sram_base + sram_addr + {10'd0, in_block_row_diff};
        end
        
        if (   WRITE_state == WRITE_READ_COMMON_0
            || WRITE_state == WRITE_READ_COMMON_1
            || WRITE_state == WRITE_FINAL_WRITE_0
            || WRITE_state == WRITE_FINAL_WRITE_1)
            SRAM_we_n = 1'b0;
    end
endmodule