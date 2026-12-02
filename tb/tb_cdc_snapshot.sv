`timescale 1ns/1ps
module tb_cdc_snapshot;
    reg src_clk=0,dst_clk=0,src_rst_n=0,dst_rst_n=0,request=0;
    reg [22:0] src_data=0;
    wire [22:0] dst_data; wire busy,valid;
    cdc_snapshot dut(.*);
    always #19 src_clk=~src_clk; always #5 dst_clk=~dst_clk;
    reg [22:0] expected;
    always @(posedge src_clk) if(src_rst_n && dut.s_state==0 && dut.req_sync!=dut.ack_toggle) expected=src_data;
    always @(negedge src_clk) if(src_rst_n) src_data<=src_data+23'h12345;
    initial begin
        repeat(4) @(negedge src_clk); src_rst_n=1; @(negedge dst_clk); dst_rst_n=1;
        for(int i=0;i<50;i++) begin
            @(negedge dst_clk); if(busy) $fatal(1,"Unexpected busy"); request=1;
            @(negedge dst_clk); request=0;
            while(!valid) @(negedge dst_clk);
            if(dst_data!==expected) $fatal(1,"Snapshot not coherent");
        end
        $display("PASS tb_cdc_snapshot"); $finish;
    end
    initial begin #100000; $fatal(1,"Timeout"); end
endmodule
