# Quartus setup

1. Confirm device part number against your DE10-Standard System Builder project. Starter QSF uses 5CSXFC6D6F31C6.
2. Open `DSD_Midterm_T7.qpf`. RTL sources are referenced relative to `quartus/`.
3. For unit RTL work, select `fifo_sync` (or `fifo_async`) as top and compile only for analysis if desired; do not program a unit-test module without suitable board wrapper and pins. Simulation can be done without Quartus compilation.
4. For final hardware restore `fifo_system_top` as top, generate PLL per `../ip/fifo_pll/README.md`, add the generated IP.
5. Import location and I/O-standard assignments for CLOCK_50, KEY[0], SW[2:0], LEDR[9:0], HEX0..HEX5[6:0] from your verified System Builder output. Check exact signal names and board pin numbers before programming. Do not blindly reuse pin assignments from a different FPGA board.
6. Finish CDC timing exceptions/constraints in the SDC using actual fitted/synthesized names. Review TimeQuest clocks, setup/hold timing, skew, and unconstrained paths.
7. In SignalTap, create `fifo_debug.stp`, choose clk_fast, add PSEL/PENABLE/PREADY/PWRITE/PADDR/PRDATA/PSLVERR plus snapshot request/ack and write status. Trigger on a completed APB transfer; capture a remote read with wait states if possible. Use clk_slow in a separate instance for read-domain internals.
8. Compile, review actual resource utilization, timing, and pin report. Generate/program the correct bitstream (your previously working SVF/openFPGALoader workflow is also an option if appropriate). Verify on-board operation before claiming success.

This starter intentionally has no board pin assignments, real generated PLL or SignalTap file; it is not yet a ready-to-program project. Do not use auto-assigned pins to program the board.
