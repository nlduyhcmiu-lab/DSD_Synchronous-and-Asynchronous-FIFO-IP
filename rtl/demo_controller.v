`timescale 1ns/1ps
// One request per slow tick or debounced button press; all inputs local to clk.
module demo_controller #(parameter TICK_CYCLES=50000000)(
    input wire clk,rst_n,manual_mode,slow_mode,continuous_en,button_pressed,
    input wire blocked,accepted, output wire enable
);
    localparam CW=(TICK_CYCLES<=1)?1:$clog2(TICK_CYCLES);
    wire [1:0] mode=manual_mode?2'd2:(slow_mode?2'd1:2'd0);
    reg [1:0] prev_mode;
    reg [CW-1:0] count;
    reg prev_button,pending;
    wire tick=(TICK_CYCLES<=1)||(count==TICK_CYCLES-1);
    wire request=(mode==2'd2)?(button_pressed&&!prev_button):
                 (mode==2'd1 && continuous_en && tick);
    // Hold request until the generator/checker accepts it (generator needs startup cycle).
    assign enable=rst_n && ((mode==0)?continuous_en:
        ((mode==prev_mode)&&pending&&((mode==2)||continuous_en)));
    always @(posedge clk) begin
        if(!rst_n) begin count<=0; prev_mode<=0; prev_button<=0; pending<=0; end
        else begin
            prev_mode<=mode; prev_button<=button_pressed;
            if(mode!=prev_mode || mode!=1 || !continuous_en || tick) count<=0;
            else count<=count+1'b1;
            if(mode!=prev_mode || mode==0 || (mode==1&&!continuous_en)) pending<=0;
            else if(pending) begin if(accepted||blocked) pending<=0; end
            else if(request&&!blocked) pending<=1;
        end
    end
endmodule
