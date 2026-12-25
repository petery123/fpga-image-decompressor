`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module milestone3 #(
    parameter SRAM_BASE_ADDRESS_BITSTREAM = 18'd10,
    parameter SRAM_BASE_ADDRESS_PRE_IDCT = 18'd37632
)(
    input logic clk,
    input logic resetn,

    input logic M3_start,
	output logic M3_done,

    output logic [17:0] SRAM_address,
    output logic [15:0] SRAM_write_data,
    output logic SRAM_we_n,
    input logic [15:0] SRAM_read_data
);

M3_state_type M3_state;

logic [63:0] bitstream_shift_reg;
logic [2:0] zero_counter;
logic [3:0] packet_length;
logic [4:0] shift_count;

logic [17:0] SRAM_read_offset;
logic [10:0] block_row_offset;
logic [17:0] column_offset;
logic [17:0] row_offset;

logic [9:0] comp_counter;
logic [1:0] comp_type;

logic count_enable;
logic block_done;

logic [2:0] i;
logic [3:0] j;

ij_addressing ij_addressing (
    .clk(clk),
    .resetn(resetn),
    .comp_type(comp_type),
    .count_enable(count_enable),
    .block_done(block_done),
    .i(i),
    .j(j)
);

logic quant_index;
logic [2:0] quant_value;

Q_select Q_select (
    .i(i),
    .j(j),
    .comp_type(comp_type),
    .quant_index(quant_index),
    .quant_value(quant_value)
);

always_comb begin: COMPONENT_type
	if(comp_counter < 294)
		comp_type = 2'd0;
	else if(comp_counter > 293 && comp_counter < 588)
		comp_type = 2'd1;
	else
		comp_type = 2'd2;
end

assign block_row_offset = comp_type == 2'd0 ? ((i << 18'd8) - (i << 18'd5)) : ((i << 18'd7) - (i << 18'd4));

always_comb begin
    case(M3_state)

    M3_IDLE: begin
        count_enable = 1'b0;

        SRAM_address = SRAM_BASE_ADDRESS_BITSTREAM - 18'd9;

        SRAM_we_n = 1'b1;
    end

    M3_LEAD_IN_1, M3_LEAD_IN_2, M3_LEAD_IN_3, M3_LEAD_IN_4, M3_LEAD_IN_5, M3_LEAD_IN_6, M3_READ, M3_READ_DELAY_1, M3_READ_DELAY_2, 
    M3_CHECK_HEADER, M3_BLOCK_COMPLETE: begin
        count_enable = 1'b0;

        SRAM_address = SRAM_BASE_ADDRESS_BITSTREAM + SRAM_read_offset;

        SRAM_we_n = 1'b1;
    end

    M3_WRITE_ZEROS, M3_WRITE_4_BIT_PAYLOAD, M3_WRITE_9_BIT_PAYLOAD, M3_WRITE_ZEROS_TO_END: begin
        count_enable = 1'b1;
        
        if(M3_state == M3_WRITE_ZEROS_TO_END)
            packet_length = 4'd3;
        else if(M3_state == M3_WRITE_4_BIT_PAYLOAD || M3_state == M3_WRITE_ZEROS)
            packet_length = 4'd6;
        else
            packet_length = 4'd10;
        
        SRAM_address = SRAM_BASE_ADDRESS_PRE_IDCT + block_row_offset + j + row_offset + column_offset;

        SRAM_we_n = 1'b0;
        
        if(M3_state == M3_WRITE_4_BIT_PAYLOAD)
            SRAM_write_data = $signed(bitstream_shift_reg[61:58]) << quant_value;
        else if(M3_state == M3_WRITE_9_BIT_PAYLOAD)
            SRAM_write_data = $signed(bitstream_shift_reg[62:54]) << quant_value;
        else
            SRAM_write_data = 16'd0;
    end

    endcase
end

always_ff @(posedge clk or negedge resetn) begin
    if(!resetn) begin
        M3_done <= 1'b0;

        SRAM_read_offset <= 18'd0;

        quant_index <= 1'd0;

        bitstream_shift_reg <= {{64{1'b0}}};

        shift_count <= 5'd0;
        zero_counter <= 3'd0;

        comp_counter <= 10'd0;
        column_offset <= 18'd0;
        row_offset <= 18'd0;

        M3_state <= M3_IDLE;
    end else begin
        case(M3_state)
        
        M3_IDLE: begin
            if(!M3_start)
                M3_done <= 1'b0;
            else if(!M3_done) begin
                SRAM_read_offset <= 18'd0;

                quant_index <= 1'd0;

                bitstream_shift_reg <= {{64{1'b0}}};

                shift_count <= 5'd0;
                zero_counter <= 3'd0;

                comp_counter <= 10'd0;
                column_offset <= 18'd0;
                row_offset <= 18'd0;
                
                M3_state <= M3_LEAD_IN_1;
            end
        end

        M3_LEAD_IN_1: begin
            SRAM_read_offset <= SRAM_read_offset + 18'd1;

            M3_state <= M3_LEAD_IN_2;
        end

        M3_LEAD_IN_2: begin
            SRAM_read_offset <= SRAM_read_offset + 18'd1;

            quant_index <= SRAM_read_data[0];
            
            M3_state <= M3_LEAD_IN_3;
        end

        M3_LEAD_IN_3: begin
            SRAM_read_offset <= SRAM_read_offset + 18'd1;

            bitstream_shift_reg[63:48] <= SRAM_read_data;

            M3_state <= M3_LEAD_IN_4;
        end

        M3_LEAD_IN_4: begin
            SRAM_read_offset <= SRAM_read_offset + 18'd1;

            bitstream_shift_reg[47:32] <= SRAM_read_data;

            M3_state <= M3_LEAD_IN_5;
        end

        M3_LEAD_IN_5: begin
            bitstream_shift_reg[31:16] <= SRAM_read_data;

            M3_state <= M3_LEAD_IN_6;
        end

        M3_LEAD_IN_6: begin
            bitstream_shift_reg[15:0] <= SRAM_read_data;

            M3_state <= M3_CHECK_HEADER;
        end

        M3_READ: begin
            SRAM_read_offset <= SRAM_read_offset + 18'd1;

            M3_state <= M3_READ_DELAY_1;
        end
        
        M3_READ_DELAY_1: begin
            M3_state <= M3_READ_DELAY_2;
        end

        M3_READ_DELAY_2: begin
            bitstream_shift_reg <= bitstream_shift_reg | (SRAM_read_data << (shift_count - 5'd16));
            
            shift_count <= shift_count - 5'd16;

            M3_state <= M3_CHECK_HEADER;
        end

        M3_CHECK_HEADER: begin
            if(bitstream_shift_reg[63:61] == 3'b000)   
                M3_state <= M3_WRITE_ZEROS_TO_END;

            else if(bitstream_shift_reg[63:61] == 3'b001) begin
                if(bitstream_shift_reg[60:58] == 3'b000) begin
                    zero_counter <= 3'd7;
                    M3_state <= M3_WRITE_ZEROS;
                end else begin
                    zero_counter <= bitstream_shift_reg[60:58] - 3'd1;
                    M3_state <= M3_WRITE_ZEROS;
                end

            end else if(bitstream_shift_reg[63:62] == 2'b01)
                M3_state <= M3_WRITE_4_BIT_PAYLOAD;

            else if(bitstream_shift_reg[63] == 1'b1)
                M3_state <= M3_WRITE_9_BIT_PAYLOAD;
        end

        M3_WRITE_ZEROS: begin
            if(zero_counter > 3'd0)
                zero_counter <= zero_counter - 3'd1;
            else begin
                bitstream_shift_reg <= bitstream_shift_reg << packet_length;
                shift_count <= shift_count + packet_length;

                if(shift_count >= 5'd16)
                    M3_state <= M3_READ;
                else
                    M3_state <= M3_CHECK_HEADER;
            end
        end
        
        M3_WRITE_4_BIT_PAYLOAD, M3_WRITE_9_BIT_PAYLOAD: begin
            bitstream_shift_reg <= bitstream_shift_reg << packet_length;
            shift_count <= shift_count + packet_length;

            if(block_done)
                M3_state <= M3_BLOCK_COMPLETE;
            else begin
                if(shift_count >= 5'd16)
                    M3_state <= M3_READ;
                else
                    M3_state <= M3_CHECK_HEADER;
            end
        end

        M3_WRITE_ZEROS_TO_END: begin
            if(block_done) begin
                bitstream_shift_reg <= bitstream_shift_reg << packet_length;
                shift_count <= shift_count + packet_length;
                
                M3_state <= M3_BLOCK_COMPLETE;
            end
        end

        M3_BLOCK_COMPLETE: begin
            comp_counter <= comp_counter + 10'd1;

            if(column_offset < (comp_type == 2'd0 ? 18'd208 : 18'd104))
                column_offset <= column_offset + (comp_type == 2'd0 ? 18'd16 : 18'd8);
            else begin 
                column_offset <= 18'd0;
                row_offset <= row_offset + (comp_type == 2'd0 ? 18'd1792 : 18'd896);
            end

            if(comp_counter == 881) begin
                M3_done = 1'b1;

                M3_state = M3_IDLE;
            end else begin
                if(shift_count >= 5'd16)
                    M3_state <= M3_READ;
                else
                    M3_state <= M3_CHECK_HEADER;
            end
        end

        endcase
    end
end

endmodule