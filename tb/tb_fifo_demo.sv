`timescale 1ns/1ps
module tb_fifo_demo;
reg CLOCK_50=0; reg [2:0] KEY=3'b111; reg [4:0] SW=0;
wire [9:0] LEDR; wire [6:0] HEX0,HEX1,HEX2,HEX3,HEX4,HEX5;
always #10 CLOCK_50=~CLOCK_50;
fifo_system_top #(.RESET_DEBOUNCE_CYCLES(3),.FAST_SW_CYCLES(2),.SLOW_SW_CYCLES(2),.APB_POLL_CYCLES(2),.FAST_DEMO_CYCLES(100),.SLOW_DEMO_CYCLES(25)) dut(.*);
task automatic check_count(input integer n);
    if(dut.sync_used_count!==n || dut.async_w_used_count!==n || dut.async_r_used_count!==n) $fatal(1,"count expected %0d: sync=%0d async_w=%0d async_r=%0d",n,dut.sync_used_count,dut.async_w_used_count,dut.async_r_used_count);
    if(dut.sync_error_count!==0 || dut.async_error_count!==0 || LEDR[9]!==0) $fatal(1,"checker/bus error");
endtask
task automatic press(input integer k);
    KEY[k]=0; #1200; KEY[k]=1; #1200;
endtask
integer i;
initial begin
    #1; KEY[0]=0; #200; KEY[0]=1; #3000;
    SW=5'b10000; #1000; check_count(0);
    for(i=1;i<=16;i=i+1) begin press(1); check_count(i); end
    press(1); check_count(16);
    for(i=15;i>=0;i=i-1) begin press(2); check_count(i); end
    press(2); check_count(0);
    SW=5'b01001; #4500; SW=5'b01000; #1500;
    if(dut.sync_used_count<2 || dut.sync_used_count>6 || dut.async_w_used_count!==dut.sync_used_count) $fatal(1,"slow write failed");
    SW=5'b01010; #12000; SW=5'b01000; #1500; check_count(0);
    SW=5'b00001; #3000; check_count(16);
    SW=5'b00010; #5000; check_count(0);
    $display("PASS tb_fifo_demo"); $finish;
end
initial begin #200000; $fatal(1,"Timeout"); end
endmodule
