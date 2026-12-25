`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module fetch_m2 #(
    parameter BRAM_BASE_ADDRESS_S_P = 8'd0,
    parameter SRAM_BASE_ADDRESS_Y = 18'd37632,
    parameter SRAM_BASE_ADDRESS_U = 18'd75264,
    parameter SRAM_BASE_ADDRESS_V = 18'd94080
)(
    input logic clk,
    input logic resetn,

    input logic fetch_start,
    output logic fetch_done,

    input logic [1:0] comp_type,
    
    input logic [15:0] SRAM_read_data,
    output logic [17:0] SRAM_address,

    output logic BRAM_write_en,
    output logic [7:0] BRAM_address,
    output logic [15:0] BRAM_write_data
);

FETCH_state_type FETCH_state;

logic [17:0] ROW_offset;
logic [17:0] COLUMN_offset;

logic [17:0] INDEX_offset;

logic [7:0] BRAM_offset;

logic [7:0] counter;
logic [3:0] COLUMN_counter;
logic [4:0] ROW_counter;

always_ff @(posedge clk or negedge resetn) begin
    if (!resetn) begin
        counter <= 8'd0;
        
        COLUMN_counter <= 4'd0;
        ROW_counter <= 5'd0;

        COLUMN_offset <= 18'd0;
        ROW_offset <= 18'd0;
        INDEX_offset <= 18'd0;

        BRAM_offset <= 8'd0;

        fetch_done <= 1'b0;

        FETCH_state <= FETCH_IDLE;
    end else begin
        case(FETCH_state)
        
        FETCH_IDLE: begin
            if(!fetch_start)
                fetch_done <= 1'b0;
            else if(!fetch_done) begin
                counter <= 8'd0;

                BRAM_offset <= 8'd0;
                
                FETCH_state <= FETCH_INITIAL_READ;
            end
        end

        FETCH_INITIAL_READ: begin          
            counter <= counter + 8'd1;

            INDEX_offset <= INDEX_offset + 18'd1;
        
            if(counter > 8'd0) begin
                FETCH_state <= FETCH_WRITE;   
            end
        end

        FETCH_WRITE: begin
            counter <= counter + 8'd1;
            
            if(counter < (comp_type == 8'd0 ? 8'd128 : 8'd64)) begin
                if(INDEX_offset > (comp_type == 8'd0 ? 8'd14 : 8'd6)) begin
                    INDEX_offset <= 18'd0;
                    ROW_offset <= ROW_offset + (comp_type == 8'd0 ? 18'd224 : 18'd112);
                end else
                    INDEX_offset <= INDEX_offset + 18'd1;   
            end 
            
            if(counter < (comp_type == 8'd0 ? 8'd129 : 8'd65))
                BRAM_offset <= BRAM_offset + 8'd1;
            else
                BRAM_offset <= 18'd0;

            if(counter == (comp_type == 8'd0 ? 8'd127 : 8'd63)) begin
                if(COLUMN_counter == 4'd13) begin
                    COLUMN_offset <= 18'd0;

                    COLUMN_counter <= 4'd0;
                    
                    if(ROW_counter == 5'd20) begin
                        ROW_counter <= 5'd0;
                        ROW_offset <= 18'd0;
                    end else
                        ROW_counter <= ROW_counter + 5'd1;
                end else begin
                    COLUMN_offset <= COLUMN_offset + (comp_type == 8'd0 ? 18'd16 : 18'd8);
                    ROW_offset <= ROW_offset - (comp_type == 8'd0 ? 18'd1568 : 18'd784);

                    COLUMN_counter <= COLUMN_counter + 4'd1;
                end 
            end

            if(counter == (comp_type == 8'd0 ? 8'd128 : 8'd64))
                fetch_done <= 1'b1;

            if(counter == (comp_type == 8'd0 ? 8'd129 : 8'd65)) begin
                counter <= 8'd0;

                BRAM_offset <= 18'd0;

                FETCH_state <= FETCH_IDLE;
            end
        end
        
        endcase
    end
end

always_comb begin: BRAM_offsets
    if(FETCH_state == FETCH_IDLE)
        BRAM_address = BRAM_BASE_ADDRESS_S_P;
    else 
        BRAM_address = BRAM_BASE_ADDRESS_S_P + BRAM_offset;
end

always_comb begin: SRAM_offsets
    if(comp_type == 2'd0)
        SRAM_address = SRAM_BASE_ADDRESS_Y + INDEX_offset + ROW_offset + COLUMN_offset;
    else if(comp_type == 2'd1)
        SRAM_address = SRAM_BASE_ADDRESS_U + INDEX_offset + ROW_offset + COLUMN_offset;
    else
        SRAM_address = SRAM_BASE_ADDRESS_V + INDEX_offset + ROW_offset + COLUMN_offset;
end

assign BRAM_write_en = FETCH_state == FETCH_WRITE ? 1'b1 : 1'b0; 
assign BRAM_write_data = SRAM_read_data;

endmodule