`timescale 1ns/1ps
// SIMULATION ONLY! Never include in Quartus synthesis. Behavioral PLL stand-in.
module fifo_pll(input wire refclk,rst,output reg outclk_0=0,outclk_1=0,output reg locked=0);
    integer n=0;
    always #5 outclk_0=~outclk_0;
    initial begin #0.125; forever #20 outclk_1=~outclk_1; end
    always @(posedge refclk or posedge rst) begin
        if(rst) begin locked<=0; n<=0; end
        else if(n<4) begin n<=n+1; locked<=0; end
        else locked<=1;
    end
endmodule
