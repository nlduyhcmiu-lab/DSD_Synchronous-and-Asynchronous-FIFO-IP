#!/usr/bin/env bash
# Alternative if Icarus supports SV queues in your installed version. Use Questa for SVA.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p results/simulation
run_case() {
  local name="$1" top="$2"; shift 2
  iverilog -g2012 -I tb -s "$top" "$@" -o "results/simulation/$name.vvp" rtl/*.v tb/fifo_pll_model.v tb/assertions.sv "tb/$top.sv"
  vvp "results/simulation/$name.vvp" | tee "results/simulation/$name.log"
  grep -q "PASS $top" "results/simulation/$name.log"
}
run_case sync_default tb_fifo_sync
run_case sync_alt tb_fifo_sync -Ptb_fifo_sync.WIDTH=12 -Ptb_fifo_sync.DEPTH=10
run_case async_default tb_fifo_async
run_case async_reader_fast tb_fifo_async -Ptb_fifo_async.W_PERIOD=23 -Ptb_fifo_async.R_PERIOD=10
run_case async_similar tb_fifo_async -Ptb_fifo_async.W_PERIOD=11 -Ptb_fifo_async.R_PERIOD=13
run_case async_alt tb_fifo_async -Ptb_fifo_async.WIDTH=12 -Ptb_fifo_async.DEPTH=8
run_case async_depth2 tb_fifo_async -Ptb_fifo_async.DEPTH=2
for top in tb_pattern tb_cdc_snapshot tb_apb_fifo_slave tb_apb_master_fsm tb_support tb_fifo_system; do run_case "$top" "$top"; done
