`timescale 1ns/1ps
module tb_fifo_async;
    parameter WIDTH=8,DEPTH=16;
    parameter integer W_PERIOD=10,R_PERIOD=27;
    localparam PW=$clog2(DEPTH)+1,AF=(DEPTH>2?DEPTH-2:DEPTH-1),AE=(DEPTH>2?2:1);
    reg wr_clk=0,rd_clk=0,wr_rst_n=0,rd_rst_n=0,wr_en=0,rd_en=0;
    reg [WIDTH-1:0] wr_data=0;
    wire [WIDTH-1:0] rd_data;
    wire rd_valid,full,empty,almost_full,almost_empty;
    wire [PW-1:0] w_used_count,r_used_count;
    fifo_async #(.WIDTH(WIDTH),.DEPTH(DEPTH)) dut(.*);
    always #(W_PERIOD/2.0) wr_clk=~wr_clk;
    // 0.125ns offset ensures no coincident write/read monitor edges for integer periods.
    initial begin #0.125; forever #(R_PERIOD/2.0) rd_clk=~rd_clk; end
    typedef logic [WIDTH-1:0] word_t;
    word_t q[$],expected;
    bit wf,rf;
    logic [PW-1:0] prev_wgray,prev_rgray,prev_wbin,prev_rbin;
    integer writes=0,reads=0,blocked_w=0,blocked_r=0,af_hits=0,ae_hits=0;
    always @(posedge wr_clk) if(wr_rst_n) begin
        wf=wr_en && !full; prev_wgray=dut.wgray; prev_wbin=dut.wbin;
        if(wr_en && full) blocked_w++;
        if(wf) begin if(q.size()>=DEPTH) $fatal(1,"Overflow"); q.push_back(wr_data); writes++; end
        #0.001;
        if(w_used_count>DEPTH || almost_full!==(w_used_count>=AF)) $fatal(1,"Write occupancy/AF");
        if(!wf && dut.wbin!==prev_wbin) $fatal(1,"Blocked write changed pointer");
        if(!$onehot0(dut.wgray^prev_wgray)) $fatal(1,"Write Gray transition");
        if(almost_full) af_hits++;
    end
    always @(posedge rd_clk) if(rd_rst_n) begin
        rf=rd_en && !empty; prev_rgray=dut.rgray; prev_rbin=dut.rbin;
        if(rd_en && empty) blocked_r++;
        if(rf) begin if(q.size()==0) $fatal(1,"Underflow"); expected=q.pop_front(); reads++; end
        #0.001;
        if(rd_valid!==rf || (rf && rd_data!==expected)) $fatal(1,"Async data/valid mismatch");
        if(r_used_count>DEPTH || almost_empty!==(r_used_count<=AE)) $fatal(1,"Read occupancy/AE");
        if(!rf && dut.rbin!==prev_rbin) $fatal(1,"Blocked read changed pointer");
        if(!$onehot0(dut.rgray^prev_rgray)) $fatal(1,"Read Gray transition");
        if(almost_empty) ae_hits++;
    end
    task automatic settle;
        begin repeat(6) @(negedge wr_clk); repeat(6) @(negedge rd_clk); #0.01;
            if(w_used_count!==q.size() || r_used_count!==q.size() || full!==(q.size()==DEPTH) || empty!==(q.size()==0)) $fatal(1,"Settled count/flags mismatch");
        end
    endtask
    initial begin
        repeat(4) @(negedge wr_clk); repeat(4) @(negedge rd_clk); #0.01; wr_rst_n=1; rd_rst_n=1;
        settle();
        @(negedge rd_clk); rd_en=1; repeat(4) @(negedge rd_clk); rd_en=0;
        @(negedge wr_clk); wr_en=1;
        for(int i=0;i<DEPTH+5;i++) begin wr_data=i; @(negedge wr_clk); end
        wr_en=0; settle(); if(!full) $fatal(1,"Expected full");
        @(negedge rd_clk); rd_en=1; repeat(DEPTH+6) @(negedge rd_clk); rd_en=0; settle(); if(!empty) $fatal(1,"Expected empty");
        fork
            begin for(int i=0;i<2000;i++) begin @(negedge wr_clk); wr_en=$urandom_range(0,1); wr_data=$urandom; end @(negedge wr_clk); wr_en=0; end
            begin for(int i=0;i<2000;i++) begin @(negedge rd_clk); rd_en=$urandom_range(0,1); end @(negedge rd_clk); rd_en=0; end
        join
        @(negedge rd_clk); rd_en=1; repeat(DEPTH+10) @(negedge rd_clk); rd_en=0; settle();
        if(q.size()!=0 || !blocked_w || !blocked_r || !af_hits || !ae_hits) $fatal(1,"Coverage incomplete");
        // Coordinated reset with nonempty FIFO; discard the old reference contents.
        @(negedge wr_clk); wr_en=1; wr_data='hA5; @(negedge wr_clk); wr_en=0;
        #0.01; wr_rst_n=0; rd_rst_n=0; q.delete(); repeat(4) @(negedge wr_clk); repeat(4) @(negedge rd_clk); #0.01; wr_rst_n=1; rd_rst_n=1; settle();
        if(!empty) $fatal(1,"Reset did not empty FIFO");
        $display("PASS tb_fifo_async WIDTH=%0d DEPTH=%0d W_PERIOD=%0d R_PERIOD=%0d writes=%0d reads=%0d blocked_w=%0d blocked_r=%0d AF=%0d AE=%0d",WIDTH,DEPTH,W_PERIOD,R_PERIOD,writes,reads,blocked_w,blocked_r,af_hits,ae_hits); $finish;
    end
    initial begin #2000000; $fatal(1,"Timeout"); end
endmodule
