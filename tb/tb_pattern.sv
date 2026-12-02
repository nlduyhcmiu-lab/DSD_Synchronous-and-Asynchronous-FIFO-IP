`timescale 1ns/1ps
module tb_pattern;
    reg clk=0,rst_n=0,enable=0,full=0,empty=1,rd_valid=0;
    reg [7:0] rd_data=0;
    wire wr_en,rd_en; wire [7:0] wr_data; wire [2:0] error_count;
    pattern_gen gen_dut(.clk(clk),.rst_n(rst_n),.enable(enable),.full(full),.wr_en(wr_en),.wr_data(wr_data));
    pattern_checker #(.ERR_WIDTH(3)) check_dut(.clk(clk),.rst_n(rst_n),.enable(enable),.empty(empty),.rd_data(rd_data),.rd_valid(rd_valid),.rd_en(rd_en),.error_count(error_count));
    always #5 clk=~clk;
    task automatic send(input [7:0] data); begin
        @(negedge clk); empty=0; rd_valid=0;
        @(posedge clk); if(!rd_en) $fatal(1,"No read request");
        @(negedge clk); empty=1; rd_data=data; rd_valid=1;
        @(negedge clk); rd_valid=0;
    end endtask
    initial begin
        repeat(3) @(negedge clk); rst_n=1; enable=1;
        repeat(5) @(negedge clk); full=1;
        begin reg [7:0] held; held=wr_data; repeat(5) @(negedge clk); if(wr_en || wr_data!==held) $fatal(1,"Generator advanced on full"); end
        send(0); send(1); if(error_count!=0) $fatal(1,"False error");
        for(int i=0;i<10;i++) send(8'hFF);
        if(error_count!==3'd7) $fatal(1,"Saturating counter failed");
        $display("PASS tb_pattern"); $finish;
    end
    initial begin #10000; $fatal(1,"Timeout"); end
endmodule
