# Run from project root: vsim -c -do tb/run_questa.do
onerror {quit -code 1}
file mkdir results/simulation
if {[file exists work]} {vdel -lib work -all}
vlib work
vlog -sv +define+ENABLE_SVA +incdir+tb {*}[glob rtl/*.v] tb/fifo_pll_model.v tb/assertions.sv {*}[glob tb/tb_*.sv]
proc run_case {name module args} {
    transcript file results/simulation/$name.log
    vsim -onfinish stop {*}$args work.$module
    run -all
    quit -sim
}
run_case sync_default tb_fifo_sync
run_case sync_alt tb_fifo_sync -gWIDTH=12 -gDEPTH=10
run_case async_default tb_fifo_async
run_case async_reader_fast tb_fifo_async -gW_PERIOD=23 -gR_PERIOD=10
run_case async_similar tb_fifo_async -gW_PERIOD=11 -gR_PERIOD=13
run_case async_alt tb_fifo_async -gWIDTH=12 -gDEPTH=8
run_case async_depth2 tb_fifo_async -gDEPTH=2
run_case pattern tb_pattern
run_case snapshot tb_cdc_snapshot
run_case apb_slave tb_apb_fifo_slave
run_case apb_master tb_apb_master_fsm
run_case support tb_support
run_case system tb_fifo_system
quit -f
