`timescale 1ns/1ps
// Portable procedural protocol assertions, plus optional SVA for Questa.
module apb_assertions(input wire PCLK,PRESETn,PSEL,PENABLE,PREADY,PSLVERR,PWRITE,
    input wire [7:0] PADDR,input wire [31:0] PWDATA,input wire [3:0] PSTRB,input wire [2:0] PPROT);
    reg prev_setup,prev_wait;
    reg [47:0] prev_payload;
    wire [47:0] payload={PADDR,PWRITE,PWDATA,PSTRB,PPROT};
    always @(posedge PCLK) begin
        if(!PRESETn) begin prev_setup<=0; prev_wait<=0; prev_payload<=0; end
        else begin
            if(PENABLE && (!PSEL || !(prev_setup || prev_wait))) $fatal(1,"APB ACCESS without SETUP/wait");
            if((prev_setup || prev_wait) && (!PSEL || !PENABLE || payload!==prev_payload)) $fatal(1,"APB control changed before completion");
            if(PSLVERR && !(PSEL && PENABLE && PREADY)) $fatal(1,"PSLVERR outside completion");
            if(PSEL && !PWRITE && PSTRB!=0) $fatal(1,"Read PSTRB must be zero");
            prev_setup<=PSEL && !PENABLE; prev_wait<=PSEL && PENABLE && !PREADY; prev_payload<=payload;
        end
    end
`ifdef ENABLE_SVA
    assert property (@(posedge PCLK) disable iff(!PRESETn) (PSEL && !PENABLE) |=> (PSEL && PENABLE && $stable(payload)));
    assert property (@(posedge PCLK) disable iff(!PRESETn) (PSEL && PENABLE && !PREADY) |=> (PSEL && PENABLE && $stable(payload)));
`endif
endmodule
