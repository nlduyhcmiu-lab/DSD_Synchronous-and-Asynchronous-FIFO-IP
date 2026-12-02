`timescale 1ns/1ps
module tb_support;
    reg clk=0,arst_n=1,raw=0;
    wire rst_n,clean;
    reg [3:0] nibble=4'hF; wire [6:0] seg_n;
    always #5 clk=~clk;
    reset_sync rst(.clk(clk),.arst_n(arst_n),.rst_n(rst_n));
    input_conditioner #(.DEBOUNCE_CYCLES(3)) cond(.clk(clk),.rst_n(rst_n),.raw_in(raw),.clean_out(clean));
    hex7seg hex(.hex_in(nibble),.seg_n(seg_n));
    initial begin
        #1; arst_n=0; #1; if(rst_n!==0) $fatal(1,"Async assertion failed");
        @(negedge clk); arst_n=1;
        @(negedge clk); if(rst_n!==0) $fatal(1,"Reset released too early");
        @(negedge clk); if(rst_n!==1) $fatal(1,"Reset failed to release");
        raw=1; @(negedge clk); raw=0; repeat(8) @(negedge clk); if(clean!==0) $fatal(1,"Bounce not filtered");
        raw=1; repeat(8) @(negedge clk); if(clean!==1) $fatal(1,"Stable input not propagated");
        nibble=4'h0; #1; if(seg_n!==7'b1000000) $fatal(1,"HEX0");
        nibble=4'h5; #1; if(seg_n!==7'b0010010) $fatal(1,"HEX5");
        nibble=4'hF; #1; if(seg_n!==7'b0001110) $fatal(1,"HEXF");
        $display("PASS tb_support"); $finish;
    end
    initial begin #10000; $fatal(1,"Timeout"); end
endmodule
