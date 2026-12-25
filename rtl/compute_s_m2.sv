`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module compute_s_m2 #(
    parameter BRAM_BASE_ADDRESS_CT8_EVEN_ROW = 8'd64,
    parameter BRAM_BASE_ADDRESS_CT8_ODD_ROW = 8'd72,
    parameter BRAM_BASE_ADDRESS_S = 8'd128,
    parameter BRAM_BASE_ADDRESS_T_EVEN = 8'd0,
    parameter BRAM_BASE_ADDRESS_T_ODD = 8'd1
)(
    input logic clk,
    input logic resetn,

    input logic compute_s_start,
    output logic compute_s_done,

    input logic [1:0] comp_type,

    output logic [7:0] CT8_BRAM_address_a,
    output logic [7:0] CT8_BRAM_address_b,
    input logic [15:0] CT8_BRAM_read_data_a,
    input logic [15:0] CT8_BRAM_read_data_b,

    output logic [7:0] T_BRAM_address_a,
    output logic [7:0] T_BRAM_address_b,
    input logic [15:0] T_BRAM_read_data_a,
    input logic [15:0] T_BRAM_read_data_b,

    output logic [7:0] S_BRAM_address_a,
    output logic [15:0] S_BRAM_write_data_a,
    output logic S_BRAM_write_en_a,

    input logic [31:0] mac_result [1:0],
    output logic [31:0] mac_mult_op_1 [1:0],
    output logic [31:0] mac_mult_op_2 [1:0],
    output logic [31:0] mac_add_op [1:0]
);

COMPUTE_S_state_type COMPUTE_S_state;

logic [2:0] ACC_counter;
logic [2:0] CT8_ROW_counter;
logic [3:0] T_COLUMN_counter;

logic [7:0] S_BRAM_offset;

logic [31:0] EVEN_accumulator;
logic [31:0] ODD_accumulator;

logic [7:0] EVEN_clipped;
logic [7:0] ODD_clipped;

logic Y_comp;
logic final_accumulation;
logic maximum_column;

assign Y_comp = comp_type == 2'd0;

assign final_accumulation = ACC_counter == 3'd6;
assign maximum_column = T_COLUMN_counter == (Y_comp ? 4'd15 : 4'd7);

assign compute_s_done = CT8_ROW_counter > 3'd3;

always_ff @(posedge clk or negedge resetn) begin
    if(!resetn) begin
        ACC_counter <= 3'd0;
        T_COLUMN_counter <= 4'd0;
        CT8_ROW_counter <= 3'd0;

        S_BRAM_offset <= 8'd0;

        EVEN_accumulator <= 32'd0;
        ODD_accumulator <= 32'd0;

        COMPUTE_S_state <= COMPUTE_S_IDLE;
    end else begin
        case(COMPUTE_S_state)

        COMPUTE_S_IDLE: begin
            if(compute_s_start) begin
                COMPUTE_S_state <= COMPUTE_S_ACCUMULATE;
            end
        end

        COMPUTE_S_ACCUMULATE: begin
            EVEN_accumulator <= mac_result[0];
            ODD_accumulator <= mac_result[1];

            ACC_counter <= ACC_counter + 3'd1;

            if(final_accumulation) begin
                if(maximum_column) begin
                    CT8_ROW_counter <= CT8_ROW_counter + 3'd1; 
                    T_COLUMN_counter <= 4'd0;
                end else
                    T_COLUMN_counter <= T_COLUMN_counter + 4'd1;

                COMPUTE_S_state <= COMPUTE_S_WRITE;
            end
        end
    
        COMPUTE_S_WRITE: begin
            EVEN_accumulator <= 32'd0;
            ODD_accumulator <= 32'd0;
            
            ACC_counter <= 3'd0;

            if(compute_s_done) begin
                T_COLUMN_counter <= 4'd0;
                CT8_ROW_counter <= 3'd0;

                S_BRAM_offset <= 8'd0;

                COMPUTE_S_state <= COMPUTE_S_IDLE;
            end else begin            
                S_BRAM_offset <= S_BRAM_offset + 8'd1;

                COMPUTE_S_state <= COMPUTE_S_ACCUMULATE;
            end
        end

        default: begin
            ACC_counter <= 3'd0;
            T_COLUMN_counter <= 4'd0;
            CT8_ROW_counter <= 3'd0;

            S_BRAM_offset <= 8'd0;

            EVEN_accumulator <= 32'd0;
            ODD_accumulator <= 32'd0;

            COMPUTE_S_state <= COMPUTE_S_IDLE;
        end

        endcase
    end
end
    
always_comb begin: BRAM_offsets
    S_BRAM_address_a = BRAM_BASE_ADDRESS_S;

    if(COMPUTE_S_state == COMPUTE_S_ACCUMULATE) begin
        CT8_BRAM_address_a = BRAM_BASE_ADDRESS_CT8_EVEN_ROW + (ACC_counter + 3'd1) + (CT8_ROW_counter << 4);
        CT8_BRAM_address_b = BRAM_BASE_ADDRESS_CT8_ODD_ROW + (ACC_counter + 3'd1) + (CT8_ROW_counter << 4);

        T_BRAM_address_a = BRAM_BASE_ADDRESS_T_EVEN + (Y_comp ? (ACC_counter + 3'd1) << 5 : (ACC_counter + 3'd1) << 4) + (T_COLUMN_counter << 1);
        T_BRAM_address_b = BRAM_BASE_ADDRESS_T_ODD + (Y_comp ? (ACC_counter + 3'd1) << 5 : (ACC_counter + 3'd1) << 4) + (T_COLUMN_counter << 1);
    end else if(COMPUTE_S_state == COMPUTE_S_WRITE) begin
        CT8_BRAM_address_a = BRAM_BASE_ADDRESS_CT8_EVEN_ROW + (CT8_ROW_counter << 4);
        CT8_BRAM_address_b = BRAM_BASE_ADDRESS_CT8_ODD_ROW + (CT8_ROW_counter << 4);
        
        T_BRAM_address_a = BRAM_BASE_ADDRESS_T_EVEN + (T_COLUMN_counter << 1);
        T_BRAM_address_b = BRAM_BASE_ADDRESS_T_ODD + (T_COLUMN_counter << 1);

        S_BRAM_address_a = BRAM_BASE_ADDRESS_S + S_BRAM_offset;
    end else begin
        CT8_BRAM_address_a = BRAM_BASE_ADDRESS_CT8_EVEN_ROW;
        CT8_BRAM_address_b = BRAM_BASE_ADDRESS_CT8_ODD_ROW;
        
        T_BRAM_address_a = BRAM_BASE_ADDRESS_T_EVEN;
        T_BRAM_address_b = BRAM_BASE_ADDRESS_T_ODD;
    end
end

always_comb begin: multiplication
    mac_mult_op_1[0] = {{16{CT8_BRAM_read_data_a[15]}}, CT8_BRAM_read_data_a};
    mac_mult_op_2[0] = ($signed({T_BRAM_read_data_a, T_BRAM_read_data_b}) + 32'sd256) >>> 9;
    mac_add_op[0] = EVEN_accumulator;

    mac_mult_op_1[1] = {{16{CT8_BRAM_read_data_b[15]}}, CT8_BRAM_read_data_b};
    mac_mult_op_2[1] = ($signed({T_BRAM_read_data_a, T_BRAM_read_data_b}) + 32'sd256) >>> 9;
    mac_add_op[1] = ODD_accumulator;
end

always_comb begin: clipping
    if(mac_result[0][31])
        EVEN_clipped = 8'd0;
    else if(|mac_result[0][30:25])
        EVEN_clipped = 8'd255;
    else
        EVEN_clipped = mac_result[0][24:17];

    if(mac_result[1][31])
        ODD_clipped = 8'd0;
    else if(|mac_result[1][30:25])
        ODD_clipped = 8'd255;
    else
        ODD_clipped = mac_result[1][24:17];
end

assign S_BRAM_write_en_a = COMPUTE_S_state == COMPUTE_S_WRITE;
assign S_BRAM_write_data_a = {EVEN_clipped, ODD_clipped};

endmodule