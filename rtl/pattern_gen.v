`timescale 1ns/1ps
module pattern_gen #(parameter WIDTH=8)(
    input wire clk,rst_n,enable,full,
    output wire wr_en,output reg [WIDTH-1:0] wr_data
);
    localparam PAUSE=1'b0,RUN=1'b1;
    reg state;
    assign wr_en=rst_n && state==RUN && enable && !full;
    always @(posedge clk) begin
        if(!rst_n) begin state<=PAUSE; wr_data<=0; end
        else begin
            case(state)
                PAUSE: if(enable) state<=RUN;
                RUN: if(!enable) state<=PAUSE;
                default: state<=PAUSE;
            endcase
            if(wr_en) wr_data<=wr_data+1'b1;
        end
    end
endmodule
