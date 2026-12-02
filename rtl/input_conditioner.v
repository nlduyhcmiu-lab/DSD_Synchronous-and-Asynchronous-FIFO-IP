`timescale 1ns/1ps
// Independent debounce per bit. Set DEBOUNCE_CYCLES=1 for plain synchronized inputs.
module input_conditioner #(
    parameter WIDTH=1, CLK_HZ=100000000, DEBOUNCE_CYCLES=CLK_HZ/100
)(input wire clk,rst_n,input wire [WIDTH-1:0] raw_in,output reg [WIDTH-1:0] clean_out);
    localparam CW=(DEBOUNCE_CYCLES<=1)?1:$clog2(DEBOUNCE_CYCLES);
    wire [WIDTH-1:0] synced;
    cdc_sync #(.WIDTH(WIDTH)) u_sync(.clk(clk),.rst_n(rst_n),.din(raw_in),.dout(synced));
    genvar i;
    generate for(i=0;i<WIDTH;i=i+1) begin:g_bit
        reg [CW-1:0] count;
        always @(posedge clk) begin
            if(!rst_n) begin count<=0; clean_out[i]<=0; end
            else if(synced[i]==clean_out[i]) count<=0;
            else if(DEBOUNCE_CYCLES<=1 || count==DEBOUNCE_CYCLES-1) begin
                clean_out[i]<=synced[i]; count<=0;
            end else count<=count+1'b1;
        end
    end endgenerate
endmodule
