`timescale 1ns/1ps
module tb_fifo_system;
    reg CLOCK_50=0; reg [2:0] KEY=3'b111; reg [4:0] SW=0;
    wire [9:0] LEDR; wire [6:0] HEX0,HEX1,HEX2,HEX3,HEX4,HEX5;
    always #10 CLOCK_50=~CLOCK_50;
    fifo_system_top #(.RESET_DEBOUNCE_CYCLES(3),.FAST_SW_CYCLES(2),.SLOW_SW_CYCLES(2),.APB_POLL_CYCLES(2)) dut(.*);
    apb_assertions protocol(.PCLK(dut.clk_fast),.PRESETn(dut.fast_rst_n),.PSEL(dut.PSEL),.PENABLE(dut.PENABLE),.PREADY(dut.PREADY),.PSLVERR(dut.PSLVERR),.PWRITE(dut.PWRITE),.PADDR(dut.PADDR),.PWDATA(dut.PWDATA),.PSTRB(dut.PSTRB),.PPROT(dut.PPROT));
    task automatic assert_no_errors;
        if(dut.sync_error_count!==0 || dut.async_error_count!==0 || LEDR[5]!==0 || LEDR[9]!==0) $fatal(1,"System checker or bus error");
    endtask
    initial begin
        #1; KEY=3'b110; #150; KEY=3'b111; #3000;
        if(LEDR[4]!==1 || LEDR[1]!==1 || LEDR[3]!==1) $fatal(1,"Startup failed");
        SW=3'b001; #4000;
        if(LEDR[0]!==1 || LEDR[2]!==1 || dut.sync_status[15:0]!==16 || HEX5!==7'b1111001 || HEX4!==7'b1000000) $fatal(1,"Sync fill display failed");
        SW=3'b101; #4000;
        if(LEDR[0]!==1 || LEDR[2]!==1 || dut.async_w_status[15:0]!==16) $fatal(1,"Async fill failed");
        assert_no_errors();
        SW=3'b110; #6000;
        if(LEDR[1]!==1 || LEDR[3]!==1 || dut.async_w_status[15:0]!==0 || dut.async_r_status[15:0]!==0 || dut.sync_status[15:0]!==0) $fatal(1,"Drain failed");
        assert_no_errors();
        SW=3'b111; #50000; assert_no_errors();
        SW=3'b000; #1000; KEY=3'b110; #200; KEY=3'b111; #3000;
        if(LEDR[1]!==1 || LEDR[4]!==1) $fatal(1,"Reset restart failed");
        assert_no_errors(); $display("PASS tb_fifo_system"); $finish;
    end
    initial begin #200000; $fatal(1,"Timeout"); end
endmodule
