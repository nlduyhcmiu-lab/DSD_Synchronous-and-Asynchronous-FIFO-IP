`timescale 1ns/1ps
module apb_master_fsm #(
    parameter ADDR_WIDTH=8,DATA_WIDTH=32,CLK_HZ=100000000,POLL_CYCLES=CLK_HZ/1000
)(
    input wire PCLK,PRESETn,
    output wire PSEL,PENABLE,PWRITE,
    output reg [ADDR_WIDTH-1:0] PADDR,
    output wire [DATA_WIDTH-1:0] PWDATA,
    output wire [DATA_WIDTH/8-1:0] PSTRB,
    output wire [2:0] PPROT,
    input wire [DATA_WIDTH-1:0] PRDATA,input wire PREADY,PSLVERR,
    output reg [DATA_WIDTH-1:0] sync_status,sync_error,async_w_status,async_r_status,async_error,
    output reg bus_error
);
    localparam IDLE=2'd0,SETUP=2'd1,ACCESS=2'd2;
    localparam CW=(POLL_CYCLES<=1)?1:$clog2(POLL_CYCLES);
    reg [1:0] state;
    reg [CW-1:0] poll_count;
    assign PSEL=(state!=IDLE); assign PENABLE=(state==ACCESS);
    assign PWRITE=1'b0; assign PWDATA=0; assign PSTRB=0; assign PPROT=0;
    always @(posedge PCLK) begin
        if(!PRESETn) begin
            state<=IDLE; PADDR<=0; poll_count<=0; bus_error<=0;
            sync_status<=32'h000A0000; sync_error<=0; async_w_status<=0;
            async_r_status<=32'h000A0000; async_error<=0;
        end else case(state)
            IDLE: if(POLL_CYCLES<=1 || poll_count==POLL_CYCLES-1) begin
                poll_count<=0; state<=SETUP;
            end else poll_count<=poll_count+1'b1;
            SETUP: state<=ACCESS;
            ACCESS: if(PREADY) begin
                if(PSLVERR) bus_error<=1;
                else case(PADDR)
                    'h00:sync_status<=PRDATA;
                    'h04:sync_error<=PRDATA;
                    'h08:async_w_status<=PRDATA;
                    'h0C:async_r_status<=PRDATA;
                    'h10:async_error<=PRDATA;
                    default:bus_error<=1;
                endcase
                PADDR<=(PADDR=='h10)?0:PADDR+4;
                state<=IDLE;
            end
            default:state<=IDLE;
        endcase
    end
endmodule
