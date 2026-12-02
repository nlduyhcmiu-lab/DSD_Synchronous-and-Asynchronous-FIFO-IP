`timescale 1ns/1ps
// APB4 read-only peripheral. DATA_WIDTH=32; COUNT_WIDTH and ERR_WIDTH <=16.
module apb_fifo_slave #(
    parameter ADDR_WIDTH=8,DATA_WIDTH=32,COUNT_WIDTH=5,ERR_WIDTH=16
)(
    input wire PCLK,PRESETn,PSEL,PENABLE,PWRITE,
    input wire [ADDR_WIDTH-1:0] PADDR,
    input wire [DATA_WIDTH-1:0] PWDATA,
    input wire [DATA_WIDTH/8-1:0] PSTRB,
    input wire [2:0] PPROT,
    output reg [DATA_WIDTH-1:0] PRDATA,
    output wire PREADY,PSLVERR,
    input wire sync_full,sync_empty,sync_almost_full,sync_almost_empty,
    input wire [COUNT_WIDTH-1:0] sync_used_count,
    input wire [ERR_WIDTH-1:0] sync_error_count,
    input wire async_full,async_almost_full,
    input wire [COUNT_WIDTH-1:0] async_w_used_count,
    output reg snapshot_request,
    input wire snapshot_busy,snapshot_valid,
    input wire [COUNT_WIDTH+ERR_WIDTH+1:0] snapshot_data
);
    localparam [ADDR_WIDTH-1:0] SYNC_STATUS='h00,SYNC_ERROR='h04,
        ASYNC_W_STATUS='h08,ASYNC_R_STATUS='h0C,ASYNC_ERROR='h10;
    localparam IDLE=3'd0,WAIT_AVAILABLE=3'd1,WAIT_SNAPSHOT=3'd2,RESPOND=3'd3;
    reg [2:0] state;
    reg response_error,remote_error_reg;
    wire [COUNT_WIDTH-1:0] remote_used=snapshot_data[COUNT_WIDTH-1:0];
    wire remote_empty=snapshot_data[COUNT_WIDTH];
    wire remote_almost_empty=snapshot_data[COUNT_WIDTH+1];
    wire [ERR_WIDTH-1:0] remote_errors=snapshot_data[COUNT_WIDTH+2+:ERR_WIDTH];
    assign PREADY=PRESETn && state==RESPOND && PSEL && PENABLE;
    assign PSLVERR=PREADY && response_error;
    always @(posedge PCLK) begin
        if(!PRESETn) begin
            state<=IDLE; PRDATA<=0; response_error<=0;
            remote_error_reg<=0; snapshot_request<=0;
        end else begin
            snapshot_request<=0;
            case(state)
                IDLE: if(PSEL && !PENABLE) begin
                    PRDATA<=0; response_error<=0;
                    if(PWRITE) begin response_error<=1; state<=RESPOND; end
                    else case(PADDR)
                        SYNC_STATUS: begin
                            PRDATA[COUNT_WIDTH-1:0]<=sync_used_count;
                            PRDATA[19:16]<={sync_almost_empty,sync_almost_full,sync_empty,sync_full};
                            state<=RESPOND;
                        end
                        SYNC_ERROR: begin PRDATA[ERR_WIDTH-1:0]<=sync_error_count; state<=RESPOND; end
                        ASYNC_W_STATUS: begin
                            PRDATA[COUNT_WIDTH-1:0]<=async_w_used_count;
                            PRDATA[16]<=async_full; PRDATA[18]<=async_almost_full; state<=RESPOND;
                        end
                        ASYNC_R_STATUS,ASYNC_ERROR: begin
                            remote_error_reg<=(PADDR==ASYNC_ERROR);
                            if(snapshot_busy) state<=WAIT_AVAILABLE;
                            else begin snapshot_request<=1; state<=WAIT_SNAPSHOT; end
                        end
                        default: begin response_error<=1; state<=RESPOND; end
                    endcase
                end
                WAIT_AVAILABLE: if(!snapshot_busy) begin snapshot_request<=1; state<=WAIT_SNAPSHOT; end
                WAIT_SNAPSHOT: if(snapshot_valid) begin
                    PRDATA<=0;
                    if(remote_error_reg) PRDATA[ERR_WIDTH-1:0]<=remote_errors;
                    else begin
                        PRDATA[COUNT_WIDTH-1:0]<=remote_used;
                        PRDATA[17]<=remote_empty; PRDATA[19]<=remote_almost_empty;
                    end
                    state<=RESPOND;
                end
                RESPOND: if(PSEL && PENABLE && PREADY) state<=IDLE;
                default:state<=IDLE;
            endcase
        end
    end
    // PPROT is accepted but not used for permissions; all writes are rejected, regardless of PSTRB.
endmodule
