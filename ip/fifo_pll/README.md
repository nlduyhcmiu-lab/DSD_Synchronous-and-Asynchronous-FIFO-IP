# PLL to generate in Quartus (not supplied)

Use the PLL IP supported for Cyclone V, typically Altera PLL. Save the IP as `fifo_pll` under this directory. Set reference 50 MHz, output clock 0 = 100 MHz, output clock 1 = 25 MHz, enable `locked` and reset input. Verify the generated module ports match `refclk`, `rst`, `outclk_0`, `outclk_1`, `locked`. If IP Catalog generates different names, adjust only the instantiation in `rtl/fifo_system_top.v` or create a wrapper. Add the generated synthesis IP/QIP file to the Quartus project. Inspect actual clock frequencies, PLL report, and generated clock constraints.

`tb/fifo_pll_model.v` is behavioral simulation only; **never synthesize it**. The FPGA must use actual PLL IP. No generated IP, bitstream, or lock/timing result is included.
