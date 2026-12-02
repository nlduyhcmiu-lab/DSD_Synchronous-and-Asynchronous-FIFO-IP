// Include inside a testbench with the standard PCLK/APB signal names.
task automatic apb_transfer(input bit write_op,input [7:0] addr,input [31:0] wd,input [3:0] strb,output logic [31:0] data,output logic error,output integer waits);
    @(negedge PCLK); PSEL=1; PENABLE=0; PWRITE=write_op; PADDR=addr; PWDATA=wd; PSTRB=strb; PPROT=0;
    @(negedge PCLK); PENABLE=1; waits=0;
    @(posedge PCLK);
    while(PREADY!==1'b1) begin waits++; if(waits>200) $fatal(1,"APB timeout"); @(posedge PCLK); end
    data=PRDATA; error=PSLVERR;
    @(negedge PCLK); PSEL=0; PENABLE=0; PWRITE=0; PSTRB=0;
endtask
task automatic apb_read(input [7:0] addr,output logic [31:0] data,output logic error);
    integer waits; apb_transfer(0,addr,0,0,data,error,waits);
endtask
task automatic apb_write(input [7:0] addr,input [31:0] data,input [3:0] strb,output logic error);
    logic [31:0] unused; integer waits; apb_transfer(1,addr,data,strb,unused,error,waits);
endtask
