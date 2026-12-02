`timescale 1ns/1ps
module fifo_system_top #(
    parameter WIDTH=8,DEPTH=16,ERR_WIDTH=16,
    parameter REF_HZ=50000000,FAST_HZ=100000000,SLOW_HZ=25000000,
    parameter RESET_DEBOUNCE_CYCLES=REF_HZ/100,
    parameter FAST_SW_CYCLES=FAST_HZ/100,
    parameter SLOW_SW_CYCLES=SLOW_HZ/100,
    parameter APB_POLL_CYCLES=FAST_HZ/1000,
    parameter FAST_DEMO_CYCLES=FAST_HZ/2, SLOW_DEMO_CYCLES=SLOW_HZ/2
)(
    input wire CLOCK_50,input wire [2:0] KEY,input wire [4:0] SW,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0,HEX1,HEX2,HEX3,HEX4,HEX5
);
    localparam COUNT_WIDTH=$clog2(DEPTH+1);
    localparam SNAP_WIDTH=COUNT_WIDTH+ERR_WIDTH+2;
    localparam RCW=(RESET_DEBOUNCE_CYCLES<=1)?1:$clog2(RESET_DEBOUNCE_CYCLES);
    wire key_released;
    reg [RCW-1:0] release_count;
    reg release_ok;
    reset_sync u_key(.clk(CLOCK_50),.arst_n(KEY[0]),.rst_n(key_released));
    // Immediate reset assertion, debounced release on the always-running reference clock.
    always @(posedge CLOCK_50 or negedge key_released) begin
        if(!key_released) begin release_count<=0; release_ok<=0; end
        else if(!release_ok) begin
            if(RESET_DEBOUNCE_CYCLES<=1 || release_count==RESET_DEBOUNCE_CYCLES-1) release_ok<=1;
            else release_count<=release_count+1'b1;
        end
    end
    wire clk_fast,clk_slow,pll_locked,fast_rst_n,slow_rst_n;
    wire common_arst_n=release_ok && pll_locked;
    // Generate this IP in Quartus (see ip/fifo_pll/README.md).
    fifo_pll u_pll(.refclk(CLOCK_50),.rst(!release_ok),.outclk_0(clk_fast),.outclk_1(clk_slow),.locked(pll_locked));
    reset_sync u_fast_reset(.clk(clk_fast),.arst_n(common_arst_n),.rst_n(fast_rst_n));
    reset_sync u_slow_reset(.clk(clk_slow),.arst_n(common_arst_n),.rst_n(slow_rst_n));
    wire [4:0] sw_fast;
    wire [2:0] sw_slow;
    wire [1:0] key_fast;
    wire key_read_slow;
    input_conditioner #(.WIDTH(5),.CLK_HZ(FAST_HZ),.DEBOUNCE_CYCLES(FAST_SW_CYCLES)) u_sw_fast(
        .clk(clk_fast),.rst_n(fast_rst_n),.raw_in(SW),.clean_out(sw_fast));
    input_conditioner #(.WIDTH(3),.CLK_HZ(SLOW_HZ),.DEBOUNCE_CYCLES(SLOW_SW_CYCLES)) u_sw_slow(
        .clk(clk_slow),.rst_n(slow_rst_n),.raw_in({SW[4:3],SW[1]}),.clean_out(sw_slow));
    input_conditioner #(.WIDTH(2),.CLK_HZ(FAST_HZ),.DEBOUNCE_CYCLES(FAST_SW_CYCLES)) u_key_fast(
        .clk(clk_fast),.rst_n(fast_rst_n),.raw_in(~KEY[2:1]),.clean_out(key_fast));
    input_conditioner #(.WIDTH(1),.CLK_HZ(SLOW_HZ),.DEBOUNCE_CYCLES(SLOW_SW_CYCLES)) u_key_slow(
        .clk(clk_slow),.rst_n(slow_rst_n),.raw_in(~KEY[2]),.clean_out(key_read_slow));
    wire sync_write_demo,sync_read_demo,async_write_demo,async_read_demo;
    wire sync_wr_en,sync_rd_en,sync_rd_valid,sync_full,sync_empty,sync_af,sync_ae;
    wire [WIDTH-1:0] sync_wr_data,sync_rd_data;
    wire [COUNT_WIDTH-1:0] sync_used_count;
    wire [ERR_WIDTH-1:0] sync_error_count;
    pattern_gen #(.WIDTH(WIDTH)) u_sync_gen(.clk(clk_fast),.rst_n(fast_rst_n),.enable(sync_write_demo),.full(sync_full),.wr_en(sync_wr_en),.wr_data(sync_wr_data));
    fifo_sync #(.WIDTH(WIDTH),.DEPTH(DEPTH)) u_sync_fifo(.clk(clk_fast),.rst_n(fast_rst_n),.wr_en(sync_wr_en),.wr_data(sync_wr_data),.rd_en(sync_rd_en),.rd_data(sync_rd_data),.rd_valid(sync_rd_valid),.full(sync_full),.empty(sync_empty),.almost_full(sync_af),.almost_empty(sync_ae),.used_count(sync_used_count));
    pattern_checker #(.WIDTH(WIDTH),.ERR_WIDTH(ERR_WIDTH)) u_sync_check(.clk(clk_fast),.rst_n(fast_rst_n),.enable(sync_read_demo),.empty(sync_empty),.rd_data(sync_rd_data),.rd_valid(sync_rd_valid),.rd_en(sync_rd_en),.error_count(sync_error_count));
    wire async_wr_en,async_rd_en,async_rd_valid,async_full,async_empty,async_af,async_ae;
    wire [WIDTH-1:0] async_wr_data,async_rd_data;
    wire [COUNT_WIDTH-1:0] async_w_used_count,async_r_used_count;
    wire [ERR_WIDTH-1:0] async_error_count;
    pattern_gen #(.WIDTH(WIDTH)) u_async_gen(.clk(clk_fast),.rst_n(fast_rst_n),.enable(async_write_demo),.full(async_full),.wr_en(async_wr_en),.wr_data(async_wr_data));
    fifo_async #(.WIDTH(WIDTH),.DEPTH(DEPTH)) u_async_fifo(.wr_clk(clk_fast),.wr_rst_n(fast_rst_n),.wr_en(async_wr_en),.wr_data(async_wr_data),.full(async_full),.almost_full(async_af),.w_used_count(async_w_used_count),.rd_clk(clk_slow),.rd_rst_n(slow_rst_n),.rd_en(async_rd_en),.rd_data(async_rd_data),.rd_valid(async_rd_valid),.empty(async_empty),.almost_empty(async_ae),.r_used_count(async_r_used_count));
    pattern_checker #(.WIDTH(WIDTH),.ERR_WIDTH(ERR_WIDTH)) u_async_check(.clk(clk_slow),.rst_n(slow_rst_n),.enable(async_read_demo),.empty(async_empty),.rd_data(async_rd_data),.rd_valid(async_rd_valid),.rd_en(async_rd_en),.error_count(async_error_count));
    demo_controller #(.TICK_CYCLES(FAST_DEMO_CYCLES)) u_demo_sync_w(
        .clk(clk_fast),.rst_n(fast_rst_n),.manual_mode(sw_fast[4]),.slow_mode(sw_fast[3]),
        .continuous_en(sw_fast[0]),.button_pressed(key_fast[0]),.blocked(sync_full),
        .accepted(sync_wr_en),.enable(sync_write_demo));
    demo_controller #(.TICK_CYCLES(FAST_DEMO_CYCLES)) u_demo_sync_r(
        .clk(clk_fast),.rst_n(fast_rst_n),.manual_mode(sw_fast[4]),.slow_mode(sw_fast[3]),
        .continuous_en(sw_fast[1]),.button_pressed(key_fast[1]),.blocked(sync_empty),
        .accepted(sync_rd_en),.enable(sync_read_demo));
    demo_controller #(.TICK_CYCLES(FAST_DEMO_CYCLES)) u_demo_async_w(
        .clk(clk_fast),.rst_n(fast_rst_n),.manual_mode(sw_fast[4]),.slow_mode(sw_fast[3]),
        .continuous_en(sw_fast[0]),.button_pressed(key_fast[0]),.blocked(async_full),
        .accepted(async_wr_en),.enable(async_write_demo));
    demo_controller #(.TICK_CYCLES(SLOW_DEMO_CYCLES)) u_demo_async_r(
        .clk(clk_slow),.rst_n(slow_rst_n),.manual_mode(sw_slow[2]),.slow_mode(sw_slow[1]),
        .continuous_en(sw_slow[0]),.button_pressed(key_read_slow),.blocked(async_empty),
        .accepted(async_rd_en),.enable(async_read_demo));
    wire snapshot_req,snapshot_busy,snapshot_valid;
    wire [SNAP_WIDTH-1:0] snapshot_data;
    wire [SNAP_WIDTH-1:0] source_status={async_error_count,async_ae,async_empty,async_r_used_count};
    cdc_snapshot #(.WIDTH(SNAP_WIDTH)) u_snapshot(.src_clk(clk_slow),.src_rst_n(slow_rst_n),.src_data(source_status),.dst_clk(clk_fast),.dst_rst_n(fast_rst_n),.request(snapshot_req),.busy(snapshot_busy),.valid(snapshot_valid),.dst_data(snapshot_data));
    wire PSEL,PENABLE,PWRITE,PREADY,PSLVERR;
    wire [7:0] PADDR; wire [31:0] PWDATA,PRDATA; wire [3:0] PSTRB; wire [2:0] PPROT;
    wire [31:0] sync_status,sync_error,async_w_status,async_r_status,async_error;
    wire bus_error;
    apb_fifo_slave #(.COUNT_WIDTH(COUNT_WIDTH),.ERR_WIDTH(ERR_WIDTH)) u_apb_slave(
        .PCLK(clk_fast),.PRESETn(fast_rst_n),.PSEL(PSEL),.PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB),.PPROT(PPROT),.PRDATA(PRDATA),.PREADY(PREADY),.PSLVERR(PSLVERR),
        .sync_full(sync_full),.sync_empty(sync_empty),.sync_almost_full(sync_af),.sync_almost_empty(sync_ae),.sync_used_count(sync_used_count),.sync_error_count(sync_error_count),.async_full(async_full),.async_almost_full(async_af),.async_w_used_count(async_w_used_count),
        .snapshot_request(snapshot_req),.snapshot_busy(snapshot_busy),.snapshot_valid(snapshot_valid),.snapshot_data(snapshot_data));
    apb_master_fsm #(.CLK_HZ(FAST_HZ),.POLL_CYCLES(APB_POLL_CYCLES)) u_apb_master(
        .PCLK(clk_fast),.PRESETn(fast_rst_n),.PSEL(PSEL),.PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB),.PPROT(PPROT),.PRDATA(PRDATA),.PREADY(PREADY),.PSLVERR(PSLVERR),
        .sync_status(sync_status),.sync_error(sync_error),.async_w_status(async_w_status),.async_r_status(async_r_status),.async_error(async_error),.bus_error(bus_error));
    wire select_async=sw_fast[2];
    wire [15:0] disp_err=select_async?async_error[15:0]:sync_error[15:0];
    wire [7:0] disp_used=select_async?async_w_status[7:0]:sync_status[7:0];
    assign LEDR[0]=select_async?async_w_status[16]:sync_status[16];
    assign LEDR[1]=select_async?async_r_status[17]:sync_status[17];
    assign LEDR[2]=select_async?async_w_status[18]:sync_status[18];
    assign LEDR[3]=select_async?async_r_status[19]:sync_status[19];
    assign LEDR[4]=fast_rst_n; // lock-qualified and synchronized run indication
    assign LEDR[5]=|disp_err; assign LEDR[6]=sw_fast[0]; assign LEDR[7]=sw_fast[1];
    assign LEDR[8]=select_async; assign LEDR[9]=bus_error;
    hex7seg u_hex0(.hex_in(disp_err[3:0]),.seg_n(HEX0));
    hex7seg u_hex1(.hex_in(disp_err[7:4]),.seg_n(HEX1));
    hex7seg u_hex2(.hex_in(disp_err[11:8]),.seg_n(HEX2));
    hex7seg u_hex3(.hex_in(disp_err[15:12]),.seg_n(HEX3));
    hex7seg u_hex4(.hex_in(disp_used[3:0]),.seg_n(HEX4));
    hex7seg u_hex5(.hex_in(disp_used[7:4]),.seg_n(HEX5));
endmodule
