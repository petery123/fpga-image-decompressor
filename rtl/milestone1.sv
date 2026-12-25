`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module milestone1 #(
    parameter Y_BASE_ADDRESS = 18'd0,
    parameter U_BASE_ADDRESS = 18'd18816,
    parameter V_BASE_ADDRESS = 18'd28224,
    parameter RGB_BASE_ADDRESS = 18'd205696
)
(  
    input logic clk, 
    input logic resetn, 
    input logic M1_start,
    input logic [15:0] SRAM_read_data, 
    output logic [15:0] SRAM_write_data, 
    output logic [17:0] SRAM_address, 
    output logic SRAM_we_n,
    output logic M1_done
);

// Upsampling and Color Space Conversion Registers and Signals

UP_CONV_state_type UP_CONV_state;

logic [17:0] Y_offset;
logic [17:0] UV_offset;
logic [17:0] RGB_offset;

logic [7:0] R_write;
logic [7:0] G_write;
logic [7:0] B_write;
logic [7:0] U_prime_clipped;
logic [7:0] V_prime_clipped;

logic [15:0] Y_buffer;
logic [7:0] U_reg [8:0];
logic [7:0] V_reg [8:0];

logic [31:0] Y_buff_shift_13_LSB;
logic [31:0] Y_buff_shift_13_MSB;

logic [31:0] R_data;
logic [31:0] G_data;
logic [31:0] B_data;
logic [31:0] V_prime;
logic [31:0] U_prime;

logic [31:0] R_write_long;
logic [31:0] G_write_long;
logic [31:0] B_write_long;

logic [5:0] common_counter;
logic [2:0] out_counter;
logic [7:0] row_counter;

// MAC Unit Signals
logic [31:0] mac_mult_op_1 [2:0];
logic [31:0] mac_mult_op_2 [2:0];
logic [31:0] mac_add_op [2:0];
logic [31:0] mac_result [2:0];

// MAC Unit Instantiation
MAC_unit mac_0 (
	.mult_op_1(mac_mult_op_1[0]),
    .mult_op_2(mac_mult_op_2[0]),
    .add_op(mac_add_op[0]),
    .result(mac_result[0])
);

MAC_unit mac_1 (
	.mult_op_1(mac_mult_op_1[1]),
    .mult_op_2(mac_mult_op_2[1]),
    .add_op(mac_add_op[1]),
    .result(mac_result[1])
);

MAC_unit mac_2 (
	.mult_op_1(mac_mult_op_1[2]),
    .mult_op_2(mac_mult_op_2[2]),
    .add_op(mac_add_op[2]),
    .result(mac_result[2])
);

// Chroma Upsampling and Colour Space Conversion FSM
always_ff @(posedge clk or negedge resetn) begin
    if(!resetn) begin
        M1_done <= 1'd0;
        
        UP_CONV_state <= IDLE;

        SRAM_address <= 18'd0;
        SRAM_we_n <= 1'b1;

        Y_offset <= 18'd0;
        UV_offset <= 18'd0;
        RGB_offset <= 18'd0;

        common_counter <= 6'd0;
        out_counter <= 3'd0;
        row_counter <= 8'd0;

        Y_buffer <= 16'd0;
        U_reg <= '{default: 8'd0};
        V_reg <= '{default: 8'd0};

        R_data <= 32'd0;
        G_data <= 32'd0;
        B_data <= 32'd0;
        V_prime <= 32'd0;
        U_prime <= 32'd0;
    end else begin
        case (UP_CONV_state)

        IDLE: begin
            if (!M1_start)
                M1_done <= 1'd0;
            else if (!M1_done) begin
                SRAM_address <= 18'd0;
                SRAM_we_n <= 1'b1;

                Y_offset <= 18'd0;
                UV_offset <= 18'd0;
                RGB_offset <= 18'd0;

                common_counter <= 6'd0;
                out_counter <= 3'd0;
                row_counter <= 8'd0;

                Y_buffer <= 16'd0;
                U_reg <= '{default: 8'd0};
                V_reg <= '{default: 8'd0};

                R_data <= 32'd0;
                G_data <= 32'd0;
                B_data <= 32'd0;
                V_prime <= 32'd0;
                U_prime <= 32'd0;

                UP_CONV_state <= START_NEW_LINE;
            end
        end

        START_NEW_LINE: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= U_BASE_ADDRESS + UV_offset;

            UP_CONV_state <= LEAD_IN_0;
        end

        LEAD_IN_0: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= V_BASE_ADDRESS + UV_offset;
            UV_offset <= UV_offset + 18'd1;

            UP_CONV_state <= LEAD_IN_1;

        end

        LEAD_IN_1: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= U_BASE_ADDRESS + UV_offset;

            UP_CONV_state <= LEAD_IN_2;
        end

        LEAD_IN_2: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= V_BASE_ADDRESS + UV_offset;
            UV_offset <= UV_offset + 18'd1;

            U_reg <= '{8'd0, 8'd0, 8'd0, 8'd0, SRAM_read_data[7:0], SRAM_read_data[15:8], SRAM_read_data[15:8], SRAM_read_data[15:8], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_3;
        end

        LEAD_IN_3: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= U_BASE_ADDRESS + UV_offset;

            V_reg <= '{8'd0, 8'd0, 8'd0, 8'd0, SRAM_read_data[7:0], SRAM_read_data[15:8], SRAM_read_data[15:8], SRAM_read_data[15:8], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_4;
        end

        LEAD_IN_4: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= V_BASE_ADDRESS + UV_offset;
            UV_offset <= UV_offset + 18'd1;

            U_reg[6:5] <= '{SRAM_read_data[7:0], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_5;
        end

        LEAD_IN_5: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= Y_BASE_ADDRESS + Y_offset;
            Y_offset <= Y_offset + 18'd1;

            V_reg[6:5] <= '{SRAM_read_data[7:0], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_6;
        end

        LEAD_IN_6: begin
            SRAM_we_n <= 1'b1;

            U_reg[8:7] <= '{SRAM_read_data[7:0], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_7;
        end

        LEAD_IN_7: begin
            SRAM_we_n <= 1'b1;

            V_reg[8:7] <= '{SRAM_read_data[7:0], SRAM_read_data[15:8]};

            UP_CONV_state <= LEAD_IN_8;
        end

        LEAD_IN_8: begin
            SRAM_we_n <= 1'b1;

            Y_buffer <= SRAM_read_data; 

            R_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];

            UP_CONV_state <= COMMON_CASE_0;
        end

        COMMON_CASE_0: begin
            SRAM_we_n <= 1'b1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_1;
        end

        COMMON_CASE_1: begin
            SRAM_we_n <= 1'b0; 
            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_2;
        end

        COMMON_CASE_2: begin
            SRAM_we_n <= 1'b1;
            SRAM_address <= Y_BASE_ADDRESS + Y_offset;
            Y_offset <= Y_offset + 18'd1;

            // Shift U_reg contents left and set the highest index to 0
            U_reg <= '{8'd0, U_reg[8], U_reg[7], U_reg[6], U_reg[5], U_reg[4], U_reg[3], U_reg[2], U_reg[1]};

            // Shift V_reg contents left and set the highest index to 0
            V_reg <= '{8'd0, V_reg[8], V_reg[7], V_reg[6], V_reg[5], V_reg[4], V_reg[3], V_reg[2], V_reg[1]};

            B_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_3;
        end

        COMMON_CASE_3: begin
            SRAM_we_n <= 1'b0;
            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            R_data <= mac_result[1];
            G_data <= mac_result[0];
            
            UP_CONV_state <= COMMON_CASE_4;
        end

        COMMON_CASE_4: begin
            SRAM_we_n <= 1'b0;

            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            G_data <= mac_result[0];
            B_data <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_5;
        end

        COMMON_CASE_5: begin
            SRAM_we_n <= 1'b1;

            SRAM_address <= U_BASE_ADDRESS + UV_offset;

            Y_buffer <= SRAM_read_data;

            R_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_6;
        end

        COMMON_CASE_6: begin
            SRAM_we_n <= 1'b1;

            SRAM_address <= V_BASE_ADDRESS + UV_offset;
            UV_offset <= UV_offset + 18'd1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_7;
        end

        COMMON_CASE_7: begin
            SRAM_we_n <= 1'b0;

            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_8;
        end

        COMMON_CASE_8: begin
            SRAM_we_n <= 1'b1;

            SRAM_address <= Y_BASE_ADDRESS + Y_offset;
            Y_offset <= Y_offset + 18'd1;

            U_reg <= '{SRAM_read_data[7:0], SRAM_read_data[15:8], U_reg[7], U_reg[6], U_reg[5], U_reg[4], U_reg[3], U_reg[2], U_reg[1]};

            B_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_9;
        end

        COMMON_CASE_9: begin
            SRAM_we_n <= 1'b0;

            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            V_reg <= '{SRAM_read_data[7:0], SRAM_read_data[15:8], V_reg[7], V_reg[6], V_reg[5], V_reg[4], V_reg[3], V_reg[2], V_reg[1]};

            R_data <= mac_result[1];
            G_data <= mac_result[0];
            
            UP_CONV_state <= COMMON_CASE_10;
        end

        COMMON_CASE_10: begin
            SRAM_we_n <= 1'b0;

            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            G_data <= mac_result[0];
            B_data <= mac_result[2];
            
            UP_CONV_state <= COMMON_CASE_11;
        end

        COMMON_CASE_11: begin
            SRAM_we_n <= 1'b1;

            Y_buffer <= SRAM_read_data;

            R_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];

            common_counter <= common_counter + 6'd1;    
            
            if(common_counter < 6'd52)
                UP_CONV_state <= COMMON_CASE_0;
            else begin
                common_counter <= 6'd0;
                UP_CONV_state <= LEAD_OUT_0;
            end
        end

        LEAD_OUT_0: begin
            SRAM_we_n <= 1'b1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];

            UP_CONV_state <= LEAD_OUT_1;
        end

        LEAD_OUT_1: begin

            SRAM_we_n <= 1'b0;
            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 18'd1;

            G_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= LEAD_OUT_2;
        end

        LEAD_OUT_2: begin
            SRAM_we_n <= 1'b1;
            
            if (out_counter < 3'd5) begin
                Y_offset <= Y_offset + 18'd1;
                SRAM_address <= Y_BASE_ADDRESS + Y_offset;
            end

            U_reg <= '{U_reg[8], U_reg[8], U_reg[7], U_reg[6], U_reg[5], U_reg[4], U_reg[3], U_reg[2], U_reg[1]};

            V_reg <= '{V_reg[8], V_reg[8], V_reg[7], V_reg[6], V_reg[5], V_reg[4], V_reg[3], V_reg[2], V_reg[1]};

            B_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];
            
            UP_CONV_state <= LEAD_OUT_3;
        end

        LEAD_OUT_3: begin
            SRAM_we_n <= 1'b0;
            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 1'd1;

            R_data <= mac_result[1];
            G_data <= mac_result[0];

            UP_CONV_state <= LEAD_OUT_4;
        end

        LEAD_OUT_4: begin
            SRAM_we_n <= 1'b0;

            SRAM_address <= RGB_BASE_ADDRESS + RGB_offset;
            RGB_offset <= RGB_offset + 1'd1;

            G_data <= mac_result[0];
            B_data <= mac_result[2];
            
            UP_CONV_state <= LEAD_OUT_5;
        end

        LEAD_OUT_5: begin
            SRAM_we_n <= 1'b1;                

            R_data <= mac_result[0];
            U_prime <= mac_result[1];
            V_prime <= mac_result[2];

            if (out_counter < 3'd5) begin 
                Y_buffer <= SRAM_read_data;

                out_counter <= out_counter + 1'd1;  

                UP_CONV_state <= LEAD_OUT_0;
            end else if (row_counter > 8'd166) begin
                out_counter <= 1'd0;
                row_counter <= 8'd0;
                M1_done <= 1'd1;

                UP_CONV_state <= IDLE;
            end else begin
                common_counter <= 6'd0;
                out_counter <= 1'd0;
                row_counter <= row_counter + 1'd1; 

                UP_CONV_state <= START_NEW_LINE;
            end
        end

        default:
            UP_CONV_state <= IDLE;

        endcase
    end
end

// Chroma Upsampling and Colour Space Conversion Calculations and Write Data Assignment
always_comb begin
    mac_mult_op_1[0] = 32'd0;
    mac_mult_op_2[0] = 32'd0;
    mac_add_op[0] = 32'd0;
    
    mac_mult_op_1[1] = 32'd0;
    mac_mult_op_2[1] = 32'd0;
    mac_add_op[1] = 32'd0;

    mac_mult_op_1[2] = 32'd0;
    mac_mult_op_2[2] = 32'd0;
    mac_add_op[2] = 32'd0;

    SRAM_write_data = 16'd0;

    case (UP_CONV_state)
        LEAD_IN_8, COMMON_CASE_5, COMMON_CASE_11, LEAD_OUT_5: begin 
            // R_even calc_0 (V - 128) * -1352
            mac_mult_op_1[0] = V_reg[3] - 8'd128;
            mac_mult_op_2[0] = 32'd12083;
            mac_add_op[0] = 32'd0;
            
            // U' calc_0 (U0 + U7) * -6
            mac_mult_op_1[1] = U_reg[0] + U_reg[7];
            mac_mult_op_2[1] = -32'sd6;
            mac_add_op[1] = 32'd0;

            // V' calc_0 (V0 + V7) * -6
            mac_mult_op_1[2] = V_reg[0] + V_reg[7];
            mac_mult_op_2[2] = -32'sd6;
            mac_add_op[2] = 32'd0;

            // although no write is intitiated in LEAD_IN_8, we can group its logic with the other states since SRAM_we_n is asserted high in LEAD_IN_8
            SRAM_write_data = {G_write, B_write};
        end 

        COMMON_CASE_0, COMMON_CASE_6, LEAD_OUT_0: begin
            // G_even calc_0 (U - 128) * -1352
            mac_mult_op_1[0] = U_reg[3] - 8'd128;
            mac_mult_op_2[0] = -32'sd1352;
            mac_add_op[0] = 32'd0;
            
            // U' calc_1 (U1 + U6) * -21
            mac_mult_op_1[1] = U_reg[1] + U_reg[6];
            mac_mult_op_2[1] = -32'sd21;
            mac_add_op[1] = U_prime;

            // V' calc_1 (V1 + V6) * -21
            mac_mult_op_1[2] = V_reg[1] + V_reg[6];
            mac_mult_op_2[2] = -32'sd21;
            mac_add_op[2] = V_prime;
        end

        COMMON_CASE_1, COMMON_CASE_7, LEAD_OUT_1: begin
            // G_even calc_1 (V - 128) * -4678
            mac_mult_op_1[0] = V_reg[3] - 8'd128;
            mac_mult_op_2[0] = -32'sd4678;
            mac_add_op[0] = G_data;
            
            // U' calc_2 (U2 + U5) * 59
            mac_mult_op_1[1] = U_reg[2] + U_reg[5];
            mac_mult_op_2[1] = 32'd59;
            mac_add_op[1] = U_prime;

            // V' calc_2 (V2 + V5) * 59
            mac_mult_op_1[2] = V_reg[2] + V_reg[5];
            mac_mult_op_2[2] = 32'd59;
            mac_add_op[2] = V_prime;
        end

        COMMON_CASE_2, COMMON_CASE_8, LEAD_OUT_2: begin
            // B_even calc_0 (U - 128) * 15409
            mac_mult_op_1[0] = U_reg[3] - 8'd128;
            mac_mult_op_2[0] = 32'd15409;
            mac_add_op[0] = 32'd0;
            
            // U' calc_3 (U3 + U4) * 224
            mac_mult_op_1[1] = U_reg[3] + U_reg[4];
            mac_mult_op_2[1] = 32'd224;
            mac_add_op[1] = U_prime;

            // V' calc_3 (V3 + V4) * 224
            mac_mult_op_1[2] = V_reg[3] + V_reg[4];
            mac_mult_op_2[2] = 32'd224;
            mac_add_op[2] = V_prime;

            SRAM_write_data = {R_write, G_write};
        end

        COMMON_CASE_3, COMMON_CASE_9, LEAD_OUT_3: begin
            // G_odd calc_0 (U' - 128) * -1352
            mac_mult_op_1[0] = U_prime_clipped - 8'd128;
            mac_mult_op_2[0] = -32'sd1352;
            mac_add_op[0] = 32'd0;
            
            // R_odd calc_0 (V' - 128) * 12083
            mac_mult_op_1[1] = V_prime_clipped - 8'd128;
            mac_mult_op_2[1] = 32'd12083;
            mac_add_op[1] = 32'd0;
        end

        COMMON_CASE_4, COMMON_CASE_10, LEAD_OUT_4: begin
            // G_odd calc_1 (V' - 128) * -4678
            mac_mult_op_1[0] = V_prime_clipped - 8'd128;
            mac_mult_op_2[0] = -32'sd4678;
            mac_add_op[0] = G_data;
            
            // B_odd calc_0 (U' - 128) * 15409
            mac_mult_op_1[2] = U_prime_clipped - 8'd128;
            mac_mult_op_2[2] = 32'd15409;
            mac_add_op[2] = 32'd0;

            SRAM_write_data = {B_write, R_write};
        end
		  
		  default: begin
				 mac_mult_op_1[0] = 32'd0;
				 mac_mult_op_2[0] = 32'd0;
				 mac_add_op[0] = 32'd0;
				 
				 mac_mult_op_1[1] = 32'd0;
				 mac_mult_op_2[1] = 32'd0;
				 mac_add_op[1] = 32'd0;

				 mac_mult_op_1[2] = 32'd0;
				 mac_mult_op_2[2] = 32'd0;
				 mac_add_op[2] = 32'd0;

				 SRAM_write_data = 16'd0;
			end

    endcase

end

// Clipping Logic

always_comb begin: clipping
    Y_buff_shift_13_LSB = Y_buffer[7:0] << 32'd13;

    Y_buff_shift_13_MSB = Y_buffer[15:8] << 32'd13;

    R_write_long = Y_buff_shift_13_MSB + R_data + 32'd4096;
    G_write_long = Y_buff_shift_13_MSB + G_data + 32'd4096;
    B_write_long = Y_buff_shift_13_LSB + B_data + 32'd4096;

    if (UP_CONV_state == COMMON_CASE_4 || UP_CONV_state == COMMON_CASE_10 || UP_CONV_state == LEAD_OUT_4) begin
        R_write_long = Y_buff_shift_13_LSB + R_data + 32'd4096;
        B_write_long = Y_buff_shift_13_MSB + B_data + 32'd4096;
    end else if (UP_CONV_state == COMMON_CASE_5 || UP_CONV_state == COMMON_CASE_11 || UP_CONV_state == LEAD_OUT_5)
        G_write_long = Y_buff_shift_13_LSB + G_data + 32'd4096;

    // Take 17:10 (performs division)
    // If OR 21:30 is HIGH then greater than 255 and clip to 255
    // If bit 31 is HIGH then it is a signed number and need to clip to 0

    if (R_write_long[31])
        R_write = 8'd0;
    else if (|R_write_long[30:21])
        R_write = 8'd255;
    else
        R_write = R_write_long[20:13];

    if (G_write_long[31])
        G_write = 8'd0;
    else if (|G_write_long[30:21])
        G_write = 8'd255;
    else
        G_write = G_write_long[20:13];
    
    if (B_write_long[31])
        B_write = 8'd0;
    else if (|B_write_long[30:21])
        B_write = 8'd255;
    else
        B_write = B_write_long[20:13];
    
    if (U_prime[31])
        U_prime_clipped = 8'd0;
    else if (|U_prime[30:17])
        U_prime_clipped = 8'd255;
    else
        U_prime_clipped = U_prime[16:9];

    if (V_prime[31])
        V_prime_clipped = 8'd0;
    else if (|V_prime[30:17])
        V_prime_clipped = 8'd255;
    else
        V_prime_clipped = V_prime[16:9];
end

endmodule