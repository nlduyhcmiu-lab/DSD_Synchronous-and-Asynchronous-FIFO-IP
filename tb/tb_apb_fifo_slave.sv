`timescale 1ns/1ps
module tb_apb_fifo_slave;
    reg PCLK=0,PRESETn=0,PSEL=0,PENABLE=0,PWRITE=0;
    reg [7:0] PADDR=0; reg [31:0] PWDATA=0; reg [3:0] PSTRB=0; reg [2:0] PPROT=0;
    wire [31:0] PRDATA; wire PREADY,PSLVERR;
    reg sync_full=0,sync_empty=1,sync_almost_full=0,sync_almost_empty=1;
    reg [4:0] sync_used_count=0,async_w_used_count=0;
    reg [15:0] sync_error_count=0;
    reg async_full=0,async_almost_full=0;
    wire snapshot_request,snapshot_busy,snapshot_valid;
    wire [22:0] snapshot_data;
    reg src_clk=0,src_rst_n=0; reg [22:0] src_data={16'h0000,1'b1,1'b1,5'd0};
    always #5 PCLK=~PCLK; always #20 src_clk=~src_clk;
    apb_fifo_slave dut(.*);
    cdc_snapshot snap(.src_clk(src_clk),.src_rst_n(src_rst_n),.src_data(src_data),.dst_clk(PCLK),.dst_rst_n(PRESETn),.request(snapshot_request),.busy(snapshot_busy),.valid(snapshot_valid),.dst_data(snapshot_data));
    apb_assertions protocol(.*);
    `include "apb_bfm.svh"
    logic [31:0] data; logic error; integer waits;
    integer read_hits=0,invalid_hits=0,write_hits=0,wait_hits=0;
    task automatic check_read(input [7:0] addr,input [31:0] expected); begin
        apb_transfer(0,addr,0,0,data,error,waits);
        if(error!==0 || data!==expected) $fatal(1,"APB read addr=%h got=%h expected=%h error=%b",addr,data,expected,error);
        read_hits++; if(waits>0) wait_hits++;
        if((addr==8'h0C || addr==8'h10) && waits==0) $fatal(1,"Expected remote wait states");
    end endtask
    initial begin
        repeat(4) @(negedge src_clk); src_rst_n=1; @(negedge PCLK); PRESETn=1;
        check_read(0,32'h000A0000); check_read(4,0); check_read(8,0); check_read(12,32'h000A0000); check_read(16,0);
        sync_full=1;sync_empty=0;sync_almost_full=1;sync_almost_empty=0;sync_used_count=16;sync_error_count=16'h1234;
        async_full=1;async_almost_full=1;async_w_used_count=16;src_data={16'hABCD,1'b0,1'b0,5'd7};
        check_read(0,32'h00050010);check_read(4,32'h1234);check_read(8,32'h00050010);check_read(12,7);check_read(16,32'hABCD);
        for(int i=0;i<16;i++) begin apb_write(4,32'hFFFFFFFF,i,error); if(error!==1) $fatal(1,"RO write accepted"); write_hits++; end
        check_read(4,32'h1234);
        for(int i=0;i<30;i++) begin
            apb_read(8'h20+$urandom_range(0,100),data,error); if(error!==1) $fatal(1,"Invalid read accepted"); invalid_hits++;
        end
        apb_read(8'h01,data,error); if(error!==1) $fatal(1,"Unaligned read accepted");
        // True back-to-back SETUP immediately follows ACCESS, with PSEL remaining asserted.
        @(negedge PCLK); PSEL=1; PENABLE=0; PADDR=0; PWRITE=0; PSTRB=0;
        @(negedge PCLK); PENABLE=1;
        @(posedge PCLK); if(!PREADY || PRDATA!==32'h00050010) $fatal(1,"First back-to-back read");
        @(negedge PCLK); PENABLE=0; PADDR=4;
        @(negedge PCLK); PENABLE=1;
        @(posedge PCLK); if(!PREADY || PRDATA!==32'h1234) $fatal(1,"Second back-to-back read");
        @(negedge PCLK); PSEL=0; PENABLE=0;
        $display("PASS tb_apb_fifo_slave reads=%0d writes_rejected=%0d invalid=%0d wait_transfers=%0d",read_hits,write_hits,invalid_hits,wait_hits); $finish;
    end
    initial begin #200000; $fatal(1,"Timeout"); end
endmodule
