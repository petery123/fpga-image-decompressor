`timescale 1ns/100ps
`ifndef DISABLE_DEFAULT_NET
`default_nettype none
`endif

`include "define_state.h"

module milestone2 (
    input logic clk, 
    input logic resetn, 

    input logic M2_start,
	output logic M2_done,

    input logic [15:0] SRAM_read_data, 
    output logic [15:0] SRAM_write_data, 
    output logic [17:0] SRAM_address, 
    output logic SRAM_we_n
);

M2_state_type M2_state;

logic [1:0] comp_type; // 0 for Y, 1 for U, 2 for V
logic [1:0] comp_type_buff [1:0];

// counts the number of blocks processed for Y, U, and V
logic [9:0] comp_counter;

logic computing_T;
logic fetching;
logic writing;

// MAC Units
logic [31:0] mac_mult_op_1 [1:0];
logic [31:0] mac_mult_op_2 [1:0];
logic [31:0] mac_add_op [1:0];
logic [31:0] mac_result [1:0];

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

// BRAM Instantiation

// BRAM_0 stores C16
// C16 is a 16x16 matrix matrix with each value stored individually in the addresses 0 to 255
// COMPUTE_T will read from C16 if comp_type is 2'd0 using ports A and B

logic [7:0] C16_BRAM_address_a;
logic [7:0] C16_BRAM_address_b;
logic [15:0] C16_BRAM_read_data_a;
logic [15:0] C16_BRAM_read_data_b;

BRAM_0 C16_BRAM (
	.address_a(C16_BRAM_address_a),
	.address_b(C16_BRAM_address_b),
	.clock(clk),
	.data_a(16'd0),
	.data_b(16'd0),
	.wren_a(1'b0),
	.wren_b(1'b0),
	.q_a(C16_BRAM_read_data_a),
	.q_b(C16_BRAM_read_data_b)
);

// BRAM_1 stores C8 and CT8
// C8 is an 8x8 matrix with each value stored individually in the addresses 0 to 63
// CT8 is an 8x8 matrix that is the transpose of C8 with each value stored individually in the addresses 64 to 127

// COMPUTE_T will read C8 from the addresses 0 to 63 if comp_type is 2'd1 or 2'd2 using ports A and B

// COMPUTE_S will read CT8 from the addresses 64 to 127 using ports A and B

// MUX needed for ports A and B on C8 and CT8 BRAM for the states COMPUTE_T and COMPUTE_S
logic [7:0] C8_CT8_BRAM_address_a;
logic [7:0] C8_CT8_BRAM_address_b;
logic [15:0] C8_CT8_BRAM_read_data_a;
logic [15:0] C8_CT8_BRAM_read_data_b;

BRAM_1 C8_CT8_BRAM (
	.address_a(C8_CT8_BRAM_address_a),
	.address_b(C8_CT8_BRAM_address_b),
	.clock(clk),
	.data_a(16'd0),
	.data_b(16'd0),
	.wren_a(1'b0),
	.wren_b(1'b0),
	.q_a(C8_CT8_BRAM_read_data_a),
	.q_b(C8_CT8_BRAM_read_data_b)
);

// BRAM_2 stores S' and S

// S' is an 8x16 matrix if comp_type is 2'd0
// S' is an 8x8 matrix if comp_type is 2'd1 or 2'd2
// S' is stored in the addresses from 0 to 127

// S is an 8x16 matrix if comp_type is 2'd0
// S is an 8x8 matrix if comp_type is 2'd1 or 2'd2
// S is stored in the addresses from 128 to 255

// FETCH will write to it using port B
// COMPUTE_T reads from it using port A
// COMPUTE_S writes to it using port A
// WRITE will read from it using port B

// MUX needed for port A on S' and S BRAM for the states COMPUTE_T and COMPUTE_S
logic [7:0] S_PRIME_S_BRAM_address_a;
logic [7:0] S_PRIME_S_BRAM_address_b;

logic [15:0] S_PRIME_S_BRAM_read_data_a;
logic [15:0] S_PRIME_S_BRAM_read_data_b;

logic S_PRIME_S_BRAM_write_en_a;
logic S_PRIME_S_BRAM_write_en_b;
logic [15:0] S_PRIME_S_BRAM_write_data_a;
logic [15:0] S_PRIME_S_BRAM_write_data_b;

BRAM_2 S_PRIME_S_BRAM (
	.address_a(S_PRIME_S_BRAM_address_a),
	.address_b(S_PRIME_S_BRAM_address_b),
	.clock(clk),
	.data_a(S_PRIME_S_BRAM_write_data_a),
	.data_b(S_PRIME_S_BRAM_write_data_b),
	.wren_a(S_PRIME_S_BRAM_write_en_a),
	.wren_b(S_PRIME_S_BRAM_write_en_b),
	.q_a(S_PRIME_S_BRAM_read_data_a),
	.q_b(S_PRIME_S_BRAM_read_data_b)
);

// BRAM_3 stores T 
// T is an 8x16 matrix if comp_type is 2'd0
// T is a 8x8 matrix if comp_type is 2'd1 or 2'd2
// Since the values of T have a bit width of 32, each value will be stored across two consecutive memory locations

// COMPUTE_T will write to it using both ports A and B
// COMPUTE_S will read from it using both ports A and B

// MUX needed for ports A and B on T BRAM for the states COMPUTE_T and COMPUTE_S
logic [7:0] T_BRAM_address_a;
logic [7:0] T_BRAM_address_b;
logic [15:0] T_BRAM_read_data_a;
logic [15:0] T_BRAM_read_data_b;
logic [15:0] T_BRAM_write_data_a;
logic [15:0] T_BRAM_write_data_b;
logic T_BRAM_write_en_a;
logic T_BRAM_write_en_b;

BRAM_3 T_BRAM (
	.address_a(T_BRAM_address_a),
	.address_b(T_BRAM_address_b),
	.clock(clk),
	.data_a(T_BRAM_write_data_a),
	.data_b(T_BRAM_write_data_b),
	.wren_a(T_BRAM_write_en_a),
	.wren_b(T_BRAM_write_en_b),
	.q_a(T_BRAM_read_data_a),
	.q_b(T_BRAM_read_data_b)
);

// M3 Registers and Signals
logic M3_start;
logic M3_done;

logic [7:0] M3_S_PRIME_BRAM_address_b;
logic [15:0] M3_S_PRIME_BRAM_write_data_b;
logic M3_S_PRIME_BRAM_write_en_b;

logic [17:0] M3_SRAM_address;
logic [15:0] M3_SRAM_read_data;

milestone3 M3_inst (
    .clk(clk),
    .resetn(resetn),
	.M2_done(M2_done),
	.M3_start(M3_start),
    .M3_done(M3_done),
	.comp_type(comp_type_buff[0]),
	.SRAM_read_data(M3_SRAM_read_data), 
    .SRAM_address(M3_SRAM_address),
    .BRAM_write_en(M3_S_PRIME_BRAM_write_en_b),
    .BRAM_address(M3_S_PRIME_BRAM_address_b),
    .BRAM_write_data(M3_S_PRIME_BRAM_write_data_b)
);

assign computing_T = (M2_state == M2_COMPUTE_T || M2_state == M2_WRITE_AND_COMPUTE_T);
assign fetching = (M2_state == M3_FETCH || M2_state == M2_COMPUTE_S_AND_FETCH);
assign writing = (M2_state == M2_WRITE || M2_state == M2_WRITE_AND_COMPUTE_T);

assign M3_SRAM_read_data = SRAM_read_data;

// Compute T Registers and Signals
logic compute_t_start;
logic compute_t_done;

logic [31:0] compute_t_mac_mult_op_1 [1:0];
logic [31:0] compute_t_mac_mult_op_2 [1:0];
logic [31:0] compute_t_mac_add_op [1:0];
logic [31:0] compute_t_mac_result [1:0];

logic [7:0] compute_t_S_prime_BRAM_address;
logic [15:0] compute_t_S_prime_BRAM_read_data;

logic [7:0] compute_t_C_BRAM_address_a;
logic [7:0] compute_t_C_BRAM_address_b;
logic [15:0] compute_t_C_BRAM_read_data_a;
logic [15:0] compute_t_C_BRAM_read_data_b;

logic [7:0] compute_t_T_BRAM_address_a;
logic [7:0] compute_t_T_BRAM_address_b;
logic [15:0] compute_t_T_BRAM_write_data_a;
logic [15:0] compute_t_T_BRAM_write_data_b;
logic compute_t_T_BRAM_write_en_a;
logic compute_t_T_BRAM_write_en_b;

compute_t_m2 compute_t_inst (
	.clk(clk),
    .resetn(resetn),
    .comp_type(comp_type_buff[0]),
    .compute_t_start(compute_t_start),
    .compute_t_done(compute_t_done),
    .mac_result(compute_t_mac_result),
    .mac_mult_op_1(compute_t_mac_mult_op_1),
    .mac_mult_op_2(compute_t_mac_mult_op_2),
    .mac_add_op(compute_t_mac_add_op),
    .S_prime_BRAM_read_data(compute_t_S_prime_BRAM_read_data),
    .S_prime_BRAM_address(compute_t_S_prime_BRAM_address),
    .C_BRAM_read_data_a(compute_t_C_BRAM_read_data_a),
    .C_BRAM_address_a(compute_t_C_BRAM_address_a),
	.C_BRAM_read_data_b(compute_t_C_BRAM_read_data_b),
    .C_BRAM_address_b(compute_t_C_BRAM_address_b),
    .T_BRAM_write_en_a(compute_t_T_BRAM_write_en_a),
    .T_BRAM_address_a(compute_t_T_BRAM_address_a),
    .T_BRAM_write_data_a(compute_t_T_BRAM_write_data_a),
    .T_BRAM_write_en_b(compute_t_T_BRAM_write_en_b),
    .T_BRAM_address_b(compute_t_T_BRAM_address_b),
    .T_BRAM_write_data_b(compute_t_T_BRAM_write_data_b)
);

// COMPUTE_S

logic compute_s_start;
logic compute_s_done;

logic [7:0] COMPUTE_S_CT8_BRAM_address_a;
logic [7:0] COMPUTE_S_CT8_BRAM_address_b;
logic [15:0] COMPUTE_S_CT8_BRAM_read_data_a;
logic [15:0] COMPUTE_S_CT8_BRAM_read_data_b;

logic [7:0] COMPUTE_S_T_BRAM_address_a;
logic [7:0] COMPUTE_S_T_BRAM_address_b;
logic [15:0] COMPUTE_S_T_BRAM_read_data_a;
logic [15:0] COMPUTE_S_T_BRAM_read_data_b;

logic [7:0] COMPUTE_S_S_BRAM_address_a;
logic [15:0] COMPUTE_S_S_BRAM_write_data_a;
logic COMPUTE_S_S_BRAM_write_en_a;

logic [31:0] COMPUTE_S_mac_mult_op_1 [1:0];
logic [31:0] COMPUTE_S_mac_mult_op_2 [1:0];
logic [31:0] COMPUTE_S_mac_add_op [1:0];
logic [31:0] COMPUTE_S_mac_result [1:0];

compute_s_m2 compute_s_inst (
	.clk(clk),
	.resetn(resetn),
	.compute_s_start(compute_s_start),
	.compute_s_done(compute_s_done),
	.comp_type(comp_type_buff[1]),
	.CT8_BRAM_address_a(COMPUTE_S_CT8_BRAM_address_a),
	.CT8_BRAM_address_b(COMPUTE_S_CT8_BRAM_address_b),
	.CT8_BRAM_read_data_a(COMPUTE_S_CT8_BRAM_read_data_a),
	.CT8_BRAM_read_data_b(COMPUTE_S_CT8_BRAM_read_data_b),
	.T_BRAM_address_a(COMPUTE_S_T_BRAM_address_a),
	.T_BRAM_address_b(COMPUTE_S_T_BRAM_address_b),
	.T_BRAM_read_data_a(COMPUTE_S_T_BRAM_read_data_a),
	.T_BRAM_read_data_b(COMPUTE_S_T_BRAM_read_data_b),
	.S_BRAM_address_a(COMPUTE_S_S_BRAM_address_a),
	.S_BRAM_write_data_a(COMPUTE_S_S_BRAM_write_data_a),
	.S_BRAM_write_en_a(COMPUTE_S_S_BRAM_write_en_a),
	.mac_result(COMPUTE_S_mac_result),
    .mac_mult_op_1(COMPUTE_S_mac_mult_op_1),
    .mac_mult_op_2(COMPUTE_S_mac_mult_op_2),
    .mac_add_op(COMPUTE_S_mac_add_op)
);

// WRITE
logic write_done;
logic write_start;

logic [15:0] WRITE_S_BRAM_read_data;
logic [7:0] WRITE_S_BRAM_address;
logic [15:0] WRITE_SRAM_write_data;
logic [17:0] WRITE_SRAM_address;
logic WRITE_SRAM_we_n;

write_m2 write_inst(
	.clk(clk),
	.resetn(resetn),
	.write_start(write_start),
	.write_done(write_done),
	.comp_type(comp_type_buff[1]),
	.S_BRAM_read_data(WRITE_S_BRAM_read_data),
	.S_BRAM_address(WRITE_S_BRAM_address),
	.SRAM_write_data(WRITE_SRAM_write_data),
	.SRAM_address(WRITE_SRAM_address),
	.SRAM_we_n(WRITE_SRAM_we_n)
);

assign SRAM_write_data = WRITE_SRAM_write_data;

always_comb begin: SRAM_control
	SRAM_address = M3_SRAM_address;
	SRAM_we_n = 1'b1;

	if(fetching) begin
		SRAM_address = M3_SRAM_address;
	end else if(writing) begin
		SRAM_address = WRITE_SRAM_address;
		SRAM_we_n = WRITE_SRAM_we_n;
	end	
end

always_comb begin: mac_control
	// Neeed to be careful not to write to accumulators with modules whe in other state
	compute_t_mac_result = mac_result;
	COMPUTE_S_mac_result = mac_result;

	if(computing_T) begin
		mac_add_op = compute_t_mac_add_op;
		mac_mult_op_1 = compute_t_mac_mult_op_1;
		mac_mult_op_2 = compute_t_mac_mult_op_2;
	end else begin
		mac_add_op = COMPUTE_S_mac_add_op;
		mac_mult_op_1 = COMPUTE_S_mac_mult_op_1;
		mac_mult_op_2 = COMPUTE_S_mac_mult_op_2;
	end	
end

always_comb begin: C8_CT8_BRAM_control
	C16_BRAM_address_a = compute_t_C_BRAM_address_a;
	C16_BRAM_address_b = compute_t_C_BRAM_address_b;
	compute_t_C_BRAM_read_data_a = C16_BRAM_read_data_a;
	compute_t_C_BRAM_read_data_b = C16_BRAM_read_data_b;

	C8_CT8_BRAM_address_a = COMPUTE_S_CT8_BRAM_address_a;
	C8_CT8_BRAM_address_b = COMPUTE_S_CT8_BRAM_address_b;
	COMPUTE_S_CT8_BRAM_read_data_a = C8_CT8_BRAM_read_data_a;
	COMPUTE_S_CT8_BRAM_read_data_b = C8_CT8_BRAM_read_data_b;

	if(computing_T && comp_type_buff[0] > 2'd0) begin
		C8_CT8_BRAM_address_a = compute_t_C_BRAM_address_a;
		C8_CT8_BRAM_address_b = compute_t_C_BRAM_address_b;
		compute_t_C_BRAM_read_data_a = C8_CT8_BRAM_read_data_a;
		compute_t_C_BRAM_read_data_b = C8_CT8_BRAM_read_data_b;
	end else begin
		C8_CT8_BRAM_address_a = COMPUTE_S_CT8_BRAM_address_a;
		C8_CT8_BRAM_address_b = COMPUTE_S_CT8_BRAM_address_b;
		COMPUTE_S_CT8_BRAM_read_data_a = C8_CT8_BRAM_read_data_a;
		COMPUTE_S_CT8_BRAM_read_data_b = C8_CT8_BRAM_read_data_b;
	end
end

// S_PRIME_S BRAM control for COMPUTE_T
assign compute_t_S_prime_BRAM_read_data = S_PRIME_S_BRAM_read_data_a;
assign WRITE_S_BRAM_read_data = S_PRIME_S_BRAM_read_data_b;
assign S_PRIME_S_BRAM_write_data_a = COMPUTE_S_S_BRAM_write_data_a;
assign S_PRIME_S_BRAM_write_data_b = M3_S_PRIME_BRAM_write_data_b;

always_comb begin: S_PRIME_S_BRAM_control
	if(writing) begin
		S_PRIME_S_BRAM_address_b = WRITE_S_BRAM_address;
		S_PRIME_S_BRAM_write_en_b = 1'b0;
	end else begin
		S_PRIME_S_BRAM_address_b = M3_S_PRIME_BRAM_address_b;
		S_PRIME_S_BRAM_write_en_b = M3_S_PRIME_BRAM_write_en_b;
	end

	if(computing_T) begin
		S_PRIME_S_BRAM_address_a = compute_t_S_prime_BRAM_address;
		S_PRIME_S_BRAM_write_en_a = 1'b0;
	end else begin
		S_PRIME_S_BRAM_address_a = COMPUTE_S_S_BRAM_address_a;
		S_PRIME_S_BRAM_write_en_a = COMPUTE_S_S_BRAM_write_en_a;
	end
end

assign COMPUTE_S_T_BRAM_read_data_a = T_BRAM_read_data_a;
assign COMPUTE_S_T_BRAM_read_data_b = T_BRAM_read_data_b;
assign T_BRAM_write_data_a = compute_t_T_BRAM_write_data_a;
assign T_BRAM_write_data_b = compute_t_T_BRAM_write_data_b;

always_comb begin: T_BRAM_control
	if(computing_T) begin
		T_BRAM_address_a = compute_t_T_BRAM_address_a;
		T_BRAM_address_b = compute_t_T_BRAM_address_b;
		T_BRAM_write_en_a = compute_t_T_BRAM_write_en_a;
		T_BRAM_write_en_b = compute_t_T_BRAM_write_en_b;
	end else begin
		T_BRAM_address_a = COMPUTE_S_T_BRAM_address_a;
		T_BRAM_address_b = COMPUTE_S_T_BRAM_address_b;
		T_BRAM_write_en_a = 1'b0;
		T_BRAM_write_en_b = 1'b0;
	end
end

always_comb begin: COMPONENT_type
	if(comp_counter < 294)
		comp_type = 2'd0;
	else if(comp_counter > 293 && comp_counter < 588)
		comp_type = 2'd1;
	else
		comp_type = 2'd2;
end

always_ff @(posedge clk, negedge resetn) begin: M2_FSM
    if (!resetn) begin
		M2_state <= M2_IDLE;

		M2_done <= 1'b0;

		comp_counter <= 10'd0;
		
		comp_type_buff <= '{2'd0, 2'd0};

        M3_start <= 1'b0;
		compute_t_start <= 1'b0;
		compute_s_start <= 1'b0;
		write_start <= 1'b0;
    end else begin
		case(M2_state)
		
		M2_IDLE: begin
			if(!M2_start)
				M2_done <= 1'b0;

			else if(!M2_done) begin
				comp_counter <= 10'd0;

				comp_type_buff <= '{2'd0, 2'd0};

				M3_start <= 1'b1;
				compute_t_start <= 1'b0;
				compute_s_start <= 1'b0;
				write_start <= 1'b0;
				M2_state <= M3_FETCH;
			end
		end

		M3_FETCH: begin
			if(M3_done) begin
				M3_start <= 1'b0; 
				compute_t_start <= 1'b1; 

				comp_counter <= comp_counter + 10'd1;
				
				M2_state <= M2_COMPUTE_T;
			end
		end

		M2_COMPUTE_T: begin
			if(compute_t_done) begin
				compute_t_start <= 1'b0; 

				compute_s_start <= 1'b1; 
				M3_start <= 1'b1; 

				M2_state <= M2_COMPUTE_S_AND_FETCH;
			end
		end
		
		M2_COMPUTE_S_AND_FETCH: begin
			if(compute_s_done) begin
				compute_s_start <= 1'b0; 

				compute_t_start <= 1'b1; 
				write_start <= 1'b1;

				M2_state <= M2_WRITE_AND_COMPUTE_T;
			end

			if(M3_done) begin
				comp_counter <= comp_counter + 10'd1;

				M3_start <= 1'b0;
			end
		end

		M2_WRITE_AND_COMPUTE_T: begin
			if(compute_t_done) begin
				compute_t_start <= 1'b0; 
				
				if(comp_counter < 882) begin
					compute_s_start <= 1'b1; 
					M3_start <= 1'b1; 

					M2_state <= M2_COMPUTE_S_AND_FETCH;
				end else begin
					compute_s_start <= 1'b1; 
					M2_state <= M2_COMPUTE_S;
				end
				
				comp_type_buff <= '{comp_type_buff[0], comp_type};
			end

			if(write_done) begin
				write_start <= 1'b0;
			end
		end

		M2_COMPUTE_S: begin
			if(compute_s_done) begin
				compute_s_start <= 1'b0; 

				write_start <= 1'b1;

				M2_state <= M2_WRITE;
			end
		end

		M2_WRITE: begin
			if(write_done) begin
				write_start <= 1'b0;

				comp_counter <= 10'd0;

				M2_done <= 1'b1;
				
				M2_state <= M2_IDLE;
			end	
		end

		default:
			M2_state <= M2_IDLE;

		endcase
    end
end
   
endmodule