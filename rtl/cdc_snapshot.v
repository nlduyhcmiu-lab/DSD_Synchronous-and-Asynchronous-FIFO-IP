`timescale 1ns/1ps
// Bundled-data handshake. Source holds payload until the next request.
// Request is a one-cycle pulse in dst_clk when !busy. Both sides reset together.
module cdc_snapshot #(parameter WIDTH=23)(
    input wire src_clk,src_rst_n,input wire [WIDTH-1:0] src_data,
    input wire dst_clk,dst_rst_n,input wire request,
    output wire busy,output reg valid,output reg [WIDTH-1:0] dst_data
);
    reg req_toggle,ack_toggle;
    wire req_sync,ack_sync;
    reg [WIDTH-1:0] held_data;
    cdc_sync u_req(.clk(src_clk),.rst_n(src_rst_n),.din(req_toggle),.dout(req_sync));
    cdc_sync u_ack(.clk(dst_clk),.rst_n(dst_rst_n),.din(ack_toggle),.dout(ack_sync));
    localparam S_IDLE=1'b0,S_ACK=1'b1;
    reg s_state;
    always @(posedge src_clk) begin
        if(!src_rst_n) begin s_state<=S_IDLE; held_data<=0; ack_toggle<=0; end
        else case(s_state)
            S_IDLE: if(req_sync!=ack_toggle) begin held_data<=src_data; s_state<=S_ACK; end
            S_ACK: begin ack_toggle<=req_sync; s_state<=S_IDLE; end
            default:s_state<=S_IDLE;
        endcase
    end
    localparam D_IDLE=2'd0,D_WAIT_ACK=2'd1,D_CAPTURE=2'd2;
    reg [1:0] d_state;
    assign busy=(d_state!=D_IDLE);
    always @(posedge dst_clk) begin
        if(!dst_rst_n) begin d_state<=D_IDLE; req_toggle<=0; valid<=0; dst_data<=0; end
        else begin
            valid<=0;
            case(d_state)
                D_IDLE: if(request) begin req_toggle<=~req_toggle; d_state<=D_WAIT_ACK; end
                D_WAIT_ACK: if(ack_sync==req_toggle) d_state<=D_CAPTURE;
                D_CAPTURE: begin dst_data<=held_data; valid<=1; d_state<=D_IDLE; end
                default:d_state<=D_IDLE;
            endcase
        end
    end
endmodule
