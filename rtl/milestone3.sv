`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module milestone3 #(
    parameter SRAM_BASE_ADDRESS_BITSTREAM = 18'd37642
)(
    input logic clk,
    input logic resetn,

    input logic M2_done,

    input logic M3_start,
	output logic M3_done,
    
    input logic [1:0] comp_type,

    output logic [17:0] SRAM_address,
    input logic [15:0] SRAM_read_data,

    output logic BRAM_write_en,
    output logic [7:0] BRAM_address,
    output logic [15:0] BRAM_write_data
);

M3_state_type M3_state;

logic [17:0] SRAM_offset;
logic [1:0] SRAM_delay_count;

logic [3:0] packet_length;
logic [4:0] shift_count;

logic [63:0] bitstream_shift_reg;

logic [2:0] zero_counter;

logic count_enable;
logic [2:0] i;
logic [3:0] j;

ij_addressing ij_addressing (
    .clk(clk),
    .resetn(resetn),
    .comp_type(comp_type),
    .count_enable(count_enable),
    .block_done(M3_done),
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

logic load;
logic Y_comp;
logic final_write;

assign Y_comp = comp_type == 2'd0;

assign BRAM_address = Y_comp ? {i, j} : {i, j[2:0]};

assign load = SRAM_delay_count == 2'd2 && shift_count >= 5'd16;

assign final_write = Y_comp ? (BRAM_address == 8'd127) : (BRAM_address == 8'd63);

always_comb begin
    M3_done = 1'b0;

    SRAM_address = SRAM_BASE_ADDRESS_BITSTREAM + SRAM_offset;

    BRAM_write_en = 1'b0;
    BRAM_write_data = 16'd0;

    count_enable = 1'b0;

    packet_length = 4'd0;

    case(M3_state)

    M3_IDLE: begin
        if(SRAM_offset == 18'd0)
            SRAM_address = SRAM_BASE_ADDRESS_BITSTREAM - 18'd9;
    end
    
    M3_WRITE_ZEROS, M3_WRITE_4_BIT_PAYLOAD, M3_WRITE_9_BIT_PAYLOAD, M3_WRITE_ZEROS_TO_END: begin
        count_enable = 1'b1;
        
        if(M3_state == M3_WRITE_ZEROS_TO_END)
            packet_length = 4'd3;
        else if(M3_state == M3_WRITE_4_BIT_PAYLOAD || M3_state == M3_WRITE_ZEROS)
            packet_length = 4'd6;
        else
            packet_length = 4'd10;

        BRAM_write_en = 1'b1;
        
        if(M3_state == M3_WRITE_4_BIT_PAYLOAD)
            BRAM_write_data = $signed(bitstream_shift_reg[61:58]) << quant_value;
        else if(M3_state == M3_WRITE_9_BIT_PAYLOAD)
            BRAM_write_data = $signed(bitstream_shift_reg[62:54]) << quant_value;
    end

    M3_BLOCK_COMPLETE: begin
        M3_done = 1'b1;
    end

    default: begin
        M3_done = 1'b0;

        SRAM_address = SRAM_BASE_ADDRESS_BITSTREAM + SRAM_offset;

        BRAM_write_en = 1'b0;
        BRAM_write_data = 16'd0;

        count_enable = 1'b0;

        packet_length = 4'd0;
    end

    endcase
end

always_ff @(posedge clk or negedge resetn) begin
    if(!resetn) begin
        SRAM_offset <= 18'd0;
        SRAM_delay_count <= 2'd0;

        quant_index <= 1'd0;

        shift_count <= 5'd0;

        bitstream_shift_reg <= {{64{1'b0}}};

        zero_counter <= 3'd0;

        M3_state <= M3_IDLE;
    end else begin
        if(M3_start) begin
            if(load || M3_state == M3_BLOCK_COMPLETE)
                SRAM_delay_count <= 2'd0;
            else if(SRAM_delay_count < 2'd2)
                SRAM_delay_count <= SRAM_delay_count + 2'd1;
        end
        
        case(M3_state)
        
        M3_IDLE: begin
            if(M2_done) begin
                SRAM_offset <= 18'd0;
                SRAM_delay_count <= 2'd0;

                quant_index <= 1'd0;

                shift_count <= 5'd0;

                bitstream_shift_reg <= {{64{1'b0}}};

                zero_counter <= 3'd0;
            end else if(M3_start) begin                
                if(SRAM_offset > 18'd0)
                    M3_state <= M3_CHECK_HEADER;
                else
                    M3_state <= M3_LEAD_IN_1;
            end
        end

        M3_LEAD_IN_1: begin
            SRAM_offset <= SRAM_offset + 18'd1;

            M3_state <= M3_LEAD_IN_2;
        end

        M3_LEAD_IN_2: begin
            SRAM_offset <= SRAM_offset + 18'd1;

            quant_index <= SRAM_read_data[0];
            
            M3_state <= M3_LEAD_IN_3;
        end

        M3_LEAD_IN_3: begin
            SRAM_offset <= SRAM_offset + 18'd1;

            bitstream_shift_reg[63:48] <= SRAM_read_data;

            M3_state <= M3_LEAD_IN_4;
        end

        M3_LEAD_IN_4: begin
            SRAM_offset <= SRAM_offset + 18'd1;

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

        M3_CHECK_HEADER: begin
            if(load) begin
                SRAM_offset <= SRAM_offset + 18'd1;

                bitstream_shift_reg <= bitstream_shift_reg | (SRAM_read_data << (shift_count - 5'd16));
                shift_count <= shift_count - 5'd16;
            end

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
                if(load)
                    SRAM_offset <= SRAM_offset + 18'd1;

                bitstream_shift_reg <= (bitstream_shift_reg << packet_length) | (load ? (SRAM_read_data << (shift_count + packet_length - 5'd16)) : 64'h0);
                shift_count <= shift_count + packet_length - (load ? 5'd16 : 5'd0);

                M3_state <= M3_CHECK_HEADER;
            end
        end
        
        M3_WRITE_4_BIT_PAYLOAD, M3_WRITE_9_BIT_PAYLOAD: begin
            if(load)
                SRAM_offset <= SRAM_offset + 18'd1;

            bitstream_shift_reg <= (bitstream_shift_reg << packet_length) | (load ? (SRAM_read_data << (shift_count + packet_length - 5'd16)) : 64'h0);
            shift_count <= shift_count + packet_length - (load ? 5'd16 : 5'd0);

            if(final_write)
                M3_state <= M3_BLOCK_COMPLETE;
            else
                M3_state <= M3_CHECK_HEADER;
        end

        M3_WRITE_ZEROS_TO_END: begin
            if(final_write) begin
                if(load)
                    SRAM_offset <= SRAM_offset + 18'd1;

                bitstream_shift_reg <= (bitstream_shift_reg << packet_length) | (load ? (SRAM_read_data << (shift_count + packet_length - 5'd16)) : 64'h0);
                shift_count <= shift_count + packet_length - (load ? 5'd16 : 5'd0);

                M3_state <= M3_BLOCK_COMPLETE;
            end else begin
                if(load) begin
                    SRAM_offset <= SRAM_offset + 18'd1;

                    bitstream_shift_reg <= bitstream_shift_reg | (SRAM_read_data << (shift_count - 5'd16));
                    shift_count <= shift_count - 5'd16;
                end
            end
        end

        M3_BLOCK_COMPLETE: begin    
            M3_state <= M3_IDLE;
        end

        default: begin
            SRAM_offset <= 18'd0;
            SRAM_delay_count <= 2'd0;

            quant_index <= 1'd0;

            shift_count <= 5'd0;

            bitstream_shift_reg <= {{64{1'b0}}};

            zero_counter <= 3'd0;

            M3_state <= M3_IDLE;
        end

        endcase
    end
end

endmodule