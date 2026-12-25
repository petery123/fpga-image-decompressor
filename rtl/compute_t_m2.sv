`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module compute_t_m2 #(
    parameter BRAM_BASE_ADDRESS_S_P = 8'd0
)(
    input logic clk,
    input logic resetn,
    input logic [1:0] comp_type,
    input logic compute_t_start,
    output logic compute_t_done,

    // mac ports for matrix multiplication muxed outside
    input logic [31:0] mac_result [1:0],
    output logic [31:0] mac_mult_op_1 [1:0],
    output logic [31:0] mac_mult_op_2 [1:0],
    output logic [31:0] mac_add_op [1:0],
    
    // reading from S' BRAM port a (1 reads each) ONLY!!
    // !!READ ONLY!! wren set to 0 in top module
    input logic [15:0] S_prime_BRAM_read_data,
    output logic [7:0] S_prime_BRAM_address,
    
    // reading from C16 or C8 (2 reads each) muxed outside (port A & B)
    // !!READ ONLY!! wren set to 0 in top module
    input logic [15:0] C_BRAM_read_data_a,
    input logic [15:0] C_BRAM_read_data_b,
    output logic [7:0] C_BRAM_address_a,
    output logic [7:0] C_BRAM_address_b,

    // writing to T (two at a time cause 32 bit)
    output logic  T_BRAM_write_en_a,
    output logic [7:0] T_BRAM_address_a,
    output logic [15:0] T_BRAM_write_data_a,
    output logic T_BRAM_write_en_b,
    output logic [7:0] T_BRAM_address_b,
    output logic [15:0] T_BRAM_write_data_b
);

COMPUTE_T_state_type compute_t_state;
COMPUTE_T_state_type compute_t_next_state;

logic [9:0] counter;
logic start_count;

logic [2:0] i_matrix;
logic [2:0] j_matrix;
logic [3:0] k_matrix;

logic [2:0] i_matrix_uv;
logic [1:0] j_matrix_uv;
logic [2:0] k_matrix_uv;

logic [3:0] j_times_2;
logic [3:0] j_times_2_p1;

logic [2:0] j_times_2_uv;
logic [2:0] j_times_2_p1_uv;

logic [7:0] write_addr_a;
logic [7:0] write_addr_a_buff;

logic [31:0] reg_acc [1:0];

logic [4:0] C_width;
logic calc_uv;

assign C_width = (comp_type == 2'd0) ? 5'd16 : 5'd8;
assign calc_uv = (comp_type > 2'd0);

assign i_matrix = counter[9:7];
assign j_matrix = counter[6:4];
assign k_matrix = counter[3:0];

assign i_matrix_uv = counter[7:5];
assign j_matrix_uv = counter[4:3];
assign k_matrix_uv = counter[2:0];

assign j_times_2 = j_matrix << 1;
assign j_times_2_p1 = j_times_2 + 4'd1;

assign j_times_2_uv = j_matrix_uv << 1;
assign j_times_2_p1_uv = j_times_2_uv + 3'd1;

always_ff @( posedge clk or negedge resetn ) begin
    if (!resetn) begin
        counter <= 10'd0;
    end else begin
        if (start_count) begin
            counter <= counter + 10'd1;
            if (calc_uv && counter == 10'd255) begin
                counter <= 10'd0;
            end
        end else 
            counter <= 10'd0;
    end
end

always_ff @( posedge clk or negedge resetn ) begin
    if (!resetn) begin
        compute_t_state <= COMP_T_IDLE;
    end else begin
        compute_t_state <= compute_t_next_state ;
    end
end

always_comb begin
    if (calc_uv) begin
        S_prime_BRAM_address = BRAM_BASE_ADDRESS_S_P + {i_matrix_uv, k_matrix_uv}; 
        C_BRAM_address_a = {2'b0, k_matrix_uv, j_times_2_uv};
        C_BRAM_address_b = {2'b0, k_matrix_uv, j_times_2_p1_uv};
        
        write_addr_a = {i_matrix_uv, j_times_2_uv} << 1;
    end else begin
        S_prime_BRAM_address = BRAM_BASE_ADDRESS_S_P + {i_matrix, k_matrix}; 
        C_BRAM_address_a = {k_matrix, j_times_2};
        C_BRAM_address_b = {k_matrix, j_times_2_p1};
        
        write_addr_a = {i_matrix, j_times_2} << 1;
    end
end

always_comb begin
    compute_t_next_state = compute_t_state;
    start_count = 1'b1;
    compute_t_done = 1'b0;

    case (compute_t_state)
        COMP_T_IDLE: begin
            start_count = 1'b0;
            if (compute_t_start && !compute_t_done)
                compute_t_next_state = COMP_T_ACC;
        end

        COMP_T_ACC: begin // accumulate state
            if (calc_uv) begin
                if (k_matrix_uv == (C_width - 5'd1)) begin
                    compute_t_next_state = COMP_T_DELAY;      
                    if ((i_matrix_uv == 3'd7) && (j_times_2_p1_uv == (C_width - 5'd1)))
                        compute_t_next_state = COMP_T_DELAY_FINISH_0;
                end 
            end else begin
                if (k_matrix == (C_width - 5'd1)) begin
                    compute_t_next_state = COMP_T_DELAY;      
                    if ((i_matrix == 3'd7) && (j_times_2_p1 == (C_width - 5'd1)))
                        compute_t_next_state = COMP_T_DELAY_FINISH_0;
                end 
            end   
        end

        COMP_T_DELAY: begin
            compute_t_next_state = COMP_T_WRITE_NEXT_ACC;
        end

        COMP_T_WRITE_NEXT_ACC: begin
            compute_t_next_state = COMP_T_ACC;
        end

        COMP_T_DELAY_FINISH_0: begin
            compute_t_next_state = COMP_T_DELAY_FINISH_1;
        end

        COMP_T_DELAY_FINISH_1: begin
            compute_t_next_state = COMP_T_FINISH;
        end

        COMP_T_FINISH: begin
            compute_t_next_state = COMP_T_IDLE;
            compute_t_done = 1'b1;
        end

        default: compute_t_next_state = COMP_T_IDLE;

    endcase
end

always_comb begin: mac_control
    mac_mult_op_1[0] = {{16{S_prime_BRAM_read_data[15]}}, S_prime_BRAM_read_data};
    mac_mult_op_2[0] = {{16{C_BRAM_read_data_a[15]}}, C_BRAM_read_data_a};

    mac_mult_op_1[1] = {{16{S_prime_BRAM_read_data[15]}}, S_prime_BRAM_read_data};
    mac_mult_op_2[1] = {{16{C_BRAM_read_data_b[15]}}, C_BRAM_read_data_b};
    
    if (k_matrix == 4'd1 || (k_matrix_uv == 3'd1 && calc_uv)) begin // when computation starts
        mac_add_op[0] = 32'd0;
        mac_add_op[1] = 32'd0;
    end else begin
        mac_add_op[0] = reg_acc[0];
        mac_add_op[1] = reg_acc[1];
    end
end

always_ff @(posedge clk or negedge resetn) begin
    if (!resetn) begin
        reg_acc[0] <= 32'd0;
        reg_acc[1] <= 32'd0;
    end else begin
        reg_acc[0] <= mac_result[0];
        reg_acc[1] <= mac_result[1];
    end
end

always_ff @(posedge clk or negedge resetn) begin
    if (!resetn) begin

        write_addr_a_buff <= 8'd0;

    end else begin

        case (compute_t_state)
            COMP_T_ACC: begin
                write_addr_a_buff <= write_addr_a;
            end
        endcase
    end
end

always_comb begin
    T_BRAM_write_en_a = 1'b0;
    T_BRAM_write_en_b = 1'b0;

    T_BRAM_write_data_a = 16'd0;
    T_BRAM_write_data_b = 16'd0;

    T_BRAM_address_a = 8'd0;
    T_BRAM_address_b = 8'd0;

    T_BRAM_write_data_a = '0;
    T_BRAM_write_data_b = '0;

    if (compute_t_state == COMP_T_DELAY 
    || compute_t_state == COMP_T_WRITE_NEXT_ACC
    || compute_t_state == COMP_T_DELAY_FINISH_0
    || compute_t_state == COMP_T_DELAY_FINISH_1) begin
        T_BRAM_write_en_a = 1'b1;
        T_BRAM_write_en_b = 1'b1;
    end

    if (compute_t_state == COMP_T_DELAY || compute_t_state == COMP_T_DELAY_FINISH_0) begin
        {T_BRAM_write_data_a, T_BRAM_write_data_b} = mac_result[0];
        T_BRAM_address_a = write_addr_a_buff;
        T_BRAM_address_b = write_addr_a_buff + 1'd1;
    end else if (compute_t_state == COMP_T_WRITE_NEXT_ACC || compute_t_state == COMP_T_DELAY_FINISH_1) begin
        {T_BRAM_write_data_a, T_BRAM_write_data_b} = reg_acc[1];
        T_BRAM_address_a = write_addr_a_buff + 2'd2;
        T_BRAM_address_b = write_addr_a_buff + 2'd3;
    end 

    
    
end
    
endmodule
