# DSD Topic 7 - DE10-Standard, V2
# Candidate constraints; verify post-fit and all timing corners.
# V2_IO_CDC_REVIEW_01
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_pll_clocks
derive_clock_uncertainty

# Mechanical inputs: only the first synchronizer stage.
set_false_path -from [get_ports {SW[*] KEY[1] KEY[2]}] -to [get_registers {*input_conditioner:*|cdc_sync:u_sync|stage1[*]}]

# External asynchronous reset, only its reset synchronizer.
# Internal reset release and pipe[0] -> pipe[1] remain timed.
set_false_path -from [get_ports {KEY[0]}] -to [get_registers {*reset_sync:u_key|pipe[*]}]

# Human-facing LEDs: no external clocked receiver.
set_false_path -from * -to [get_ports {LEDR[*]}]
set_false_path -from * -to [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]

# Gray pointer skew: 90% of the shortest relevant period (10 ns).
# Keep normal setup and hold checks on both related PLL domains.
# Include replicated source registers if present in the post-fit netlist.
set_max_skew -from [get_registers {*u_async_fifo|wgray[*]*}] -to [get_registers {*u_wgray_to_r|stage1[*]}] 9.000
set_max_skew -from [get_registers {*u_async_fifo|rgray[*]*}] -to [get_registers {*u_rgray_to_w|stage1[*]}] 9.000

# Snapshot held_data -> dst_data retains regular setup/hold constraints.
# Review targeted path delay and handshake RTL before CDC sign-off.
# No blanket clock group exceptions or internal reset exceptions.
