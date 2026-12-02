`timescale 1ns/1ps
module tb_fifo_sync;
    parameter WIDTH=8,DEPTH=16;
    localparam AF=(DEPTH>2?DEPTH-2:DEPTH-1),AE=(DEPTH>2?2:1);
    reg clk=0,rst_n=0,wr_en=0,rd_en=0;
    reg [WIDTH-1:0] wr_data=0;
    wire [WIDTH-1:0] rd_data;
    wire rd_valid,full,empty,almost_full,almost_empty;
    wire [$clog2(DEPTH+1)-1:0] used_count;
    fifo_sync #(.WIDTH(WIDTH),.DEPTH(DEPTH)) dut(.*);
    always #5 clk=~clk;
    typedef logic [WIDTH-1:0] word_t;
    word_t q[$],expected;
    bit wf,rf;
    integer writes=0,reads=0,blocked_w=0,blocked_r=0,both=0,af_hits=0,ae_hits=0;
    always @(posedge clk) begin
        if(!rst_n) begin q.delete(); #1; if(used_count!==0 || empty!==1 || rd_valid!==0) $fatal(1,"Reset failed"); end
        else begin
            if(full!==(q.size()==DEPTH) || empty!==(q.size()==0)) $fatal(1,"Incorrect boundary flag");
            wf=wr_en && !full; rf=rd_en && !empty;
            if(wr_en && full) blocked_w++;
            if(rd_en && empty) blocked_r++;
            if(wf && rf) both++;
            if(rf) begin expected=q.pop_front(); reads++; end
            if(wf) begin q.push_back(wr_data); writes++; end
            #1;
            if(rd_valid!==rf || (rf && rd_data!==expected)) $fatal(1,"Read data/valid mismatch");
            if(used_count!==q.size() || full!==(q.size()==DEPTH) || empty!==(q.size()==0) || almost_full!==(q.size()>=AF) || almost_empty!==(q.size()<=AE)) $fatal(1,"Count/flags mismatch");
            if(q.size()==AF) af_hits++;
            if(q.size()==AE) ae_hits++;
        end
    end
    task automatic step(input bit w,r,input word_t data); begin
        @(negedge clk); wr_en=w; rd_en=r; wr_data=data;
    end endtask
    initial begin
        repeat(3) @(negedge clk); rst_n=1;
        step(0,1,0);
        for(int i=0;i<DEPTH;i++) step(1,0,i);
        step(1,0,'hAA); step(1,1,'hBB);
        for(int i=0;i<DEPTH+2;i++) step(0,1,0);
        step(1,1,'h11); step(1,1,'h22);
        for(int i=0;i<2000;i++) step($urandom_range(0,1),$urandom_range(0,1),$urandom);
        for(int i=0;i<DEPTH+2;i++) step(0,1,0);
        step(0,0,0); @(negedge clk);
        if(q.size()!=0 || !blocked_w || !blocked_r || !both || !af_hits || !ae_hits) $fatal(1,"Coverage incomplete");
        step(1,0,'h77); @(negedge clk); rst_n=0; wr_en=0; rd_en=0;
        repeat(3) @(negedge clk); rst_n=1;
        step(1,0,'h99); step(0,1,0); step(0,0,0); @(negedge clk);
        $display("PASS tb_fifo_sync WIDTH=%0d DEPTH=%0d writes=%0d reads=%0d blocked_w=%0d blocked_r=%0d both=%0d AF=%0d AE=%0d",WIDTH,DEPTH,writes,reads,blocked_w,blocked_r,both,af_hits,ae_hits); $finish;
    end
    initial begin #1000000; $fatal(1,"Timeout"); end
endmodule
