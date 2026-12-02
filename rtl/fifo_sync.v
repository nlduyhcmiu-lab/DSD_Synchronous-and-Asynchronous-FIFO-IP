`timescale 1ns/1ps
// Standard registered-read FIFO. DEPTH >= 2, not necessarily a power of two.
module fifo_sync #(
    parameter WIDTH=8, DEPTH=16,
    parameter AF_LEVEL=(DEPTH>2 ? DEPTH-2 : DEPTH-1),
    parameter AE_LEVEL=(DEPTH>2 ? 2 : 1)
)(
    input wire clk, rst_n, wr_en,
    input wire [WIDTH-1:0] wr_data,
    input wire rd_en,
    output reg [WIDTH-1:0] rd_data,
    output reg rd_valid,
    output wire full, empty, almost_full, almost_empty,
    output reg [$clog2(DEPTH+1)-1:0] used_count
);
    localparam AW=$clog2(DEPTH);
    reg [WIDTH-1:0] mem [0:DEPTH-1];
    reg [AW-1:0] wr_ptr, rd_ptr;
    wire wr_fire = rst_n && wr_en && !full;
    wire rd_fire = rst_n && rd_en && !empty;
    assign full = (used_count == DEPTH);
    assign empty = (used_count == 0);
    assign almost_full = (used_count >= AF_LEVEL);
    assign almost_empty = (used_count <= AE_LEVEL);
    always @(posedge clk) begin
        if (wr_fire) mem[wr_ptr] <= wr_data;
    end
    always @(posedge clk) begin
        if (!rst_n) begin
            wr_ptr <= 0; rd_ptr <= 0; used_count <= 0;
            rd_data <= 0; rd_valid <= 0;
        end else begin
            rd_valid <= rd_fire;
            if (wr_fire) wr_ptr <= (wr_ptr == DEPTH-1) ? 0 : wr_ptr+1'b1;
            if (rd_fire) begin
                rd_ptr <= (rd_ptr == DEPTH-1) ? 0 : rd_ptr+1'b1;
                rd_data <= mem[rd_ptr];
            end
            case ({wr_fire,rd_fire})
                2'b10: used_count <= used_count+1'b1;
                2'b01: used_count <= used_count-1'b1;
                default: used_count <= used_count;
            endcase
        end
    end
endmodule
