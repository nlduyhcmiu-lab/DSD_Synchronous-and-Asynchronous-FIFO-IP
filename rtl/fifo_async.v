`timescale 1ns/1ps
// Dual-clock FIFO. DEPTH must be a power of two >= 2; reset BOTH domains together.
module fifo_async #(
    parameter WIDTH=8, DEPTH=16,
    parameter AF_LEVEL=(DEPTH>2 ? DEPTH-2 : DEPTH-1),
    parameter AE_LEVEL=(DEPTH>2 ? 2 : 1)
)(
    input wire wr_clk, wr_rst_n, wr_en,
    input wire [WIDTH-1:0] wr_data,
    output reg full,
    output wire almost_full,
    output wire [$clog2(DEPTH):0] w_used_count,
    input wire rd_clk, rd_rst_n, rd_en,
    output reg [WIDTH-1:0] rd_data,
    output reg rd_valid, empty,
    output wire almost_empty,
    output wire [$clog2(DEPTH):0] r_used_count
);
    localparam AW=$clog2(DEPTH), PW=AW+1;
    // Full comparison in Gray space: invert the two most significant bits.
    localparam [PW-1:0] FULL_MASK = {2'b11,{(PW-2){1'b0}}};
    reg [WIDTH-1:0] mem [0:DEPTH-1];
    reg [PW-1:0] wbin, rbin, wgray, rgray;
    wire [PW-1:0] wgray_sync, rgray_sync;
    wire wr_fire = wr_rst_n && wr_en && !full;
    wire rd_fire = rd_rst_n && rd_en && !empty;
    wire [PW-1:0] wbin_next=wbin+wr_fire;
    wire [PW-1:0] rbin_next=rbin+rd_fire;
    wire [PW-1:0] wgray_next=(wbin_next>>1)^wbin_next;
    wire [PW-1:0] rgray_next=(rbin_next>>1)^rbin_next;
    function [PW-1:0] gray2bin;
        input [PW-1:0] g;
        integer i;
        begin
            gray2bin[PW-1]=g[PW-1];
            for(i=PW-2;i>=0;i=i-1) gray2bin[i]=gray2bin[i+1]^g[i];
        end
    endfunction
    cdc_sync #(.WIDTH(PW)) u_rgray_to_w(.clk(wr_clk),.rst_n(wr_rst_n),.din(rgray),.dout(rgray_sync));
    cdc_sync #(.WIDTH(PW)) u_wgray_to_r(.clk(rd_clk),.rst_n(rd_rst_n),.din(wgray),.dout(wgray_sync));
    assign w_used_count=wbin-gray2bin(rgray_sync);
    assign r_used_count=gray2bin(wgray_sync)-rbin;
    assign almost_full=(w_used_count>=AF_LEVEL);
    assign almost_empty=(r_used_count<=AE_LEVEL);
    always @(posedge wr_clk) if(wr_fire) mem[wbin[AW-1:0]]<=wr_data;
    always @(posedge wr_clk) begin
        if(!wr_rst_n) begin wbin<=0; wgray<=0; full<=0; end
        else begin
            wbin<=wbin_next; wgray<=wgray_next;
            full<=(wgray_next==(rgray_sync^FULL_MASK));
        end
    end
    always @(posedge rd_clk) begin
        if(!rd_rst_n) begin rbin<=0; rgray<=0; empty<=1; rd_valid<=0; rd_data<=0; end
        else begin
            rbin<=rbin_next; rgray<=rgray_next;
            empty<=(rgray_next==wgray_sync);
            rd_valid<=rd_fire;
            if(rd_fire) rd_data<=mem[rbin[AW-1:0]];
        end
    end
endmodule
