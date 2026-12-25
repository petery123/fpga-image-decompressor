# activate waveform simulation

view wave

# format signal names in waveform

configure wave -signalnamewidth 1
configure wave -timeline 0
configure wave -timelineunits us

# add signals to waveform

add wave -divider -height 20 {Top-level signals}
add wave -bin UUT/CLOCK_50_I
add wave -bin UUT/resetn
add wave UUT/top_state
add wave -uns UUT/UART_timer

add wave -divider -height 10 {SRAM signals}
add wave -uns UUT/SRAM_address
add wave -hex UUT/SRAM_write_data
add wave -bin UUT/SRAM_we_n
add wave -hex UUT/SRAM_read_data

add wave -divider -height 10 {VGA signals}
add wave -bin UUT/VGA_unit/VGA_HSYNC_O
add wave -bin UUT/VGA_unit/VGA_VSYNC_O
add wave -uns UUT/VGA_unit/pixel_X_pos
add wave -uns UUT/VGA_unit/pixel_Y_pos
add wave -hex UUT/VGA_unit/VGA_red
add wave -hex UUT/VGA_unit/VGA_green
add wave -hex UUT/VGA_unit/VGA_blue

add wave -divider -height 10 {M2 FSM}
add wave -hex UUT/M2_unit/M2_state
add wave -uns UUT/M2_unit/comp_counter
add wave -uns UUT/M2_unit/comp_type
add wave -uns UUT/M2_unit/comp_type_buff
add wave -uns UUT/M2_unit/M2_done

add wave -divider -height 10 {M3}
add wave UUT/M2_unit/M3_inst/M3_state
add wave -bin UUT/M2_unit/M3_inst/M3_start
add wave -bin UUT/M2_unit/M3_inst/M3_done
add wave -uns UUT/M2_unit/M3_inst/comp_type
add wave -uns UUT/M2_unit/M3_inst/SRAM_offset
add wave -uns UUT/M2_unit/M3_inst/SRAM_delay_count
add wave -uns UUT/M2_unit/M3_inst/load
add wave -uns UUT/M2_unit/M3_inst/BRAM_address
add wave -hex UUT/M2_unit/M3_inst/BRAM_write_en
add wave -hex UUT/M2_unit/M3_inst/BRAM_write_data
add wave -hex UUT/M2_unit/M3_inst/bitstream_shift_reg
add wave -bin -label {bitstream[63:58]} {UUT/M2_unit/M3_inst/bitstream_shift_reg[63:58]}
add wave -bin -label {bitstream[57:51]} {UUT/M2_unit/M3_inst/bitstream_shift_reg[57:52]}
add wave -bin -label {bitstream[63:54]} {UUT/M2_unit/M3_inst/bitstream_shift_reg[63:54]}
add wave -bin -label {bitstream[53:44]} {UUT/M2_unit/M3_inst/bitstream_shift_reg[53:44]}
add wave -uns UUT/M2_unit/M3_inst/shift_count
add wave -uns UUT/M2_unit/M3_inst/packet_length
add wave -uns UUT/M2_unit/M3_inst/quant_index
add wave -uns UUT/M2_unit/M3_inst/quant_value
add wave -uns UUT/M2_unit/M3_inst/zero_counter
add wave -bin UUT/M2_unit/M3_inst/count_enable
add wave -uns UUT/M2_unit/M3_inst/i
add wave -uns UUT/M2_unit/M3_inst/j
add wave UUT/M2_unit/M3_inst/ij_addressing/IJ_ADDR_state;

add wave -divider -height 10 {COMPUTE_T}
add wave -hex UUT/M2_unit/compute_t_inst/comp_type
add wave -uns UUT/M2_unit/compute_t_C_BRAM_address_a
add wave -uns UUT/M2_unit/compute_t_C_BRAM_address_b
add wave -uns UUT/M2_unit/compute_t_inst/counter
add wave -uns UUT/M2_unit/compute_t_inst/compute_t_state
add wave -uns UUT/M2_unit/compute_t_inst/S_prime_BRAM_address
add wave -dec UUT/M2_unit/compute_t_inst/S_prime_BRAM_read_data
add wave -uns UUT/M2_unit/compute_t_inst/C_BRAM_address_a
add wave -uns UUT/M2_unit/compute_t_inst/C_BRAM_address_b
add wave -dec UUT/M2_unit/compute_t_inst/C_BRAM_read_data_a
add wave -dec UUT/M2_unit/compute_t_inst/C_BRAM_read_data_b
add wave -dec UUT/M2_unit/compute_t_inst/mac_add_op
add wave -dec UUT/M2_unit/compute_t_inst/mac_mult_op_1
add wave -dec UUT/M2_unit/compute_t_inst/mac_mult_op_2
add wave -dec UUT/M2_unit/compute_t_inst/mac_result
add wave -dec UUT/M2_unit/compute_t_inst/i_matrix
add wave -dec UUT/M2_unit/compute_t_inst/j_matrix
add wave -dec UUT/M2_unit/compute_t_inst/k_matrix
add wave -dec UUT/M2_unit/compute_t_inst/write_addr_a
add wave -uns UUT/M2_unit/compute_t_inst/T_BRAM_address_a
add wave -uns UUT/M2_unit/compute_t_inst/T_BRAM_address_a
add wave -uns UUT/M2_unit/compute_t_inst/T_BRAM_write_en_a
add wave -hex UUT/M2_unit/compute_t_inst/T_BRAM_write_data_a
add wave -uns UUT/M2_unit/compute_t_inst/T_BRAM_address_b
add wave -uns UUT/M2_unit/compute_t_inst/T_BRAM_write_en_b
add wave -hex UUT/M2_unit/compute_t_inst/T_BRAM_write_data_b
add wave -hex UUT/M2_unit/compute_t_inst/reg_acc
add wave -hex UUT/M2_unit/compute_t_start
add wave -hex UUT/M2_unit/compute_t_done

add wave -divider -height 10 {COMPUTE_S}
add wave -hex UUT/M2_unit/compute_s_inst/comp_type
add wave -hex UUT/M2_unit/compute_s_start
add wave -hex UUT/M2_unit/compute_s_done
add wave UUT/M2_unit/compute_s_inst/COMPUTE_S_state
add wave -uns UUT/M2_unit/compute_s_inst/ACC_counter
add wave -uns UUT/M2_unit/compute_s_inst/CT8_ROW_counter
add wave -uns UUT/M2_unit/compute_s_inst/T_COLUMN_counter
add wave -hex UUT/M2_unit/compute_s_inst/final_accumulation
add wave -hex UUT/M2_unit/compute_s_inst/maximum_column
add wave -uns UUT/M2_unit/compute_s_inst/S_BRAM_offset
add wave -uns UUT/M2_unit/compute_s_inst/CT8_BRAM_address_a
add wave -uns UUT/M2_unit/compute_s_inst/CT8_BRAM_address_b
add wave -dec UUT/M2_unit/compute_s_inst/CT8_BRAM_read_data_a
add wave -dec UUT/M2_unit/compute_s_inst/CT8_BRAM_read_data_b
add wave -uns UUT/M2_unit/compute_s_inst/T_BRAM_address_a
add wave -uns UUT/M2_unit/compute_s_inst/T_BRAM_address_b
add wave -dec UUT/M2_unit/compute_s_inst/T_BRAM_read_data_a
add wave -dec UUT/M2_unit/compute_s_inst/T_BRAM_read_data_b
add wave -dec UUT/M2_unit/compute_s_inst/mac_mult_op_1
add wave -dec UUT/M2_unit/compute_s_inst/mac_mult_op_2
add wave -dec UUT/M2_unit/compute_s_inst/mac_add_op
add wave -dec UUT/M2_unit/compute_s_inst/mac_result
add wave -dec UUT/M2_unit/compute_s_inst/EVEN_accumulator
add wave -dec UUT/M2_unit/compute_s_inst/ODD_accumulator
add wave -uns UUT/M2_unit/compute_s_inst/EVEN_clipped
add wave -uns UUT/M2_unit/compute_s_inst/ODD_clipped
add wave -uns UUT/M2_unit/compute_s_inst/S_BRAM_address_a
add wave -hex UUT/M2_unit/compute_s_inst/S_BRAM_write_en_a
add wave -hex UUT/M2_unit/compute_s_inst/S_BRAM_write_data_a

add wave -divider -height 10 {WRITE}
add wave -hex UUT/M2_unit/write_inst/comp_type
add wave -hex UUT/M2_unit/write_start
add wave -hex UUT/M2_unit/write_done
add wave UUT/M2_unit/write_inst/WRITE_state
add wave -uns UUT/M2_unit/write_inst/bram_addr
add wave -uns UUT/M2_unit/write_inst/S_BRAM_address
add wave -uns UUT/M2_unit/write_inst/S_BRAM_read_data
add wave -uns UUT/M2_unit/S_PRIME_S_BRAM_read_data_b
add wave -uns UUT/M2_unit/S_PRIME_S_BRAM_write_en_b
add wave -uns UUT/M2_unit/S_PRIME_S_BRAM_address_b
add wave -uns UUT/M2_unit/write_inst/data_buff
add wave -uns UUT/M2_unit/write_inst/block_top_left_offset
add wave -uns UUT/M2_unit/write_inst/block_col_count
add wave -uns UUT/M2_unit/write_inst/block_row_count
add wave -uns UUT/M2_unit/write_inst/sram_addr
add wave -uns UUT/M2_unit/write_inst/SRAM_address
add wave -uns UUT/M2_unit/write_inst/SRAM_we_n
add wave -hex UUT/M2_unit/write_inst/SRAM_write_data


