`timescale 1ns/1ps
// Only for single-bit controls or a registered Gray vector, not a changing binary bus.
module cdc_sync #(parameter WIDTH=1, parameter [WIDTH-1:0] RESET_VALUE=0)(
    input wire clk, rst_n,
    input wire [WIDTH-1:0] din,
    output wire [WIDTH-1:0] dout
);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION \"FORCED IF ASYNCHRONOUS\"" *)
    reg [WIDTH-1:0] stage1, stage2;
    always @(posedge clk) begin
        if (!rst_n) begin stage1 <= RESET_VALUE; stage2 <= RESET_VALUE; end
        else begin stage1 <= din; stage2 <= stage1; end
    end
    assign dout=stage2;
endmodule
