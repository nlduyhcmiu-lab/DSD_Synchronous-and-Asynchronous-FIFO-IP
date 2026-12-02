`timescale 1ns/1ps
module pattern_checker #(parameter WIDTH=8,ERR_WIDTH=16)(
    input wire clk,rst_n,enable,empty,
    input wire [WIDTH-1:0] rd_data,input wire rd_valid,
    output wire rd_en,output reg [ERR_WIDTH-1:0] error_count
);
    localparam WAIT_DATA=1'b0,CHECK_DATA=1'b1;
    reg state;
    reg [WIDTH-1:0] expected_data;
    assign rd_en=rst_n && state==WAIT_DATA && enable && !empty;
    always @(posedge clk) begin
        if(!rst_n) begin state<=WAIT_DATA; expected_data<=0; error_count<=0; end
        else case(state)
            WAIT_DATA: if(rd_en) state<=CHECK_DATA;
            CHECK_DATA: if(rd_valid) begin
                if(rd_data!=expected_data && !(&error_count)) error_count<=error_count+1'b1;
                expected_data<=expected_data+1'b1;
                state<=WAIT_DATA;
            end
            default: state<=WAIT_DATA;
        endcase
    end
endmodule
