`timescale 1ns/1ps
// Asynchronous assertion, synchronous release. STAGES >= 2.
module reset_sync #(parameter STAGES=2)(input wire clk, arst_n, output wire rst_n);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION \"FORCED IF ASYNCHRONOUS\"" *)
    reg [STAGES-1:0] pipe;
    always @(posedge clk or negedge arst_n)
        if(!arst_n) pipe<=0;
        else pipe<={pipe[STAGES-2:0],1'b1};
    assign rst_n=pipe[STAGES-1];
endmodule
