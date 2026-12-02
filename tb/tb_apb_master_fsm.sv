`timescale 1ns/1ps
module tb_apb_master_fsm;
    reg PCLK=0,PRESETn=0;
    wire PSEL,PENABLE,PWRITE; wire [7:0] PADDR; wire [31:0] PWDATA; wire [3:0] PSTRB; wire [2:0] PPROT;
    reg [31:0] PRDATA; wire PREADY,PSLVERR;
    wire [31:0] sync_status,sync_error,async_w_status,async_r_status,async_error;
    wire bus_error;
    integer remaining=0,completed=0;
    reg inject_error=0;
    always #5 PCLK=~PCLK;
    apb_master_fsm #(.POLL_CYCLES(1)) dut(.*);
    apb_assertions protocol(.*);
    always @* PRDATA=32'h12340000 | {24'b0,PADDR};
    assign PREADY=PSEL && PENABLE && remaining==0;
    assign PSLVERR=PREADY && inject_error;
    always @(posedge PCLK) begin
        if(!PRESETn) begin remaining<=0; completed<=0; end
        else if(PSEL && !PENABLE) remaining<=$urandom_range(0,5);
        else if(PSEL && PENABLE) begin
            if(!PREADY) remaining<=remaining-1;
            else begin if(PADDR!==(completed%5)*4 || PWRITE) $fatal(1,"Incorrect polling sequence"); completed<=completed+1; end
        end
    end
    initial begin
        repeat(3) @(negedge PCLK); PRESETn=1;
        while(completed<10) @(negedge PCLK);
        if(sync_status!==32'h12340000 || sync_error!==32'h12340004 || async_w_status!==32'h12340008 || async_r_status!==32'h1234000C || async_error!==32'h12340010 || bus_error) $fatal(1,"Master cache mismatch");
        inject_error=1; while(!bus_error) @(negedge PCLK);
        inject_error=0; repeat(30) @(negedge PCLK); if(!bus_error) $fatal(1,"Sticky error cleared unexpectedly");
        $display("PASS tb_apb_master_fsm transfers=%0d",completed); $finish;
    end
    initial begin #100000; $fatal(1,"Timeout"); end
endmodule
