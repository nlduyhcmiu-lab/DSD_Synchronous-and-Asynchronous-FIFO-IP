# Parameterized Synchronous & Asynchronous FIFO IP with Gray-Code CDC and AMBA APB4 Interface

**Course:** Digital System Design (Midterm Project — Topic 7)  
**Target Platform:** Terasic DE10-Standard — Intel/Altera Cyclone V SoC (`5CSXFC6D6F31C6`)  
**Toolchain:** Quartus Prime Lite Edition 25.1 (`25.1std.0 Build 1129`) · SystemVerilog / Icarus Verilog / QuestaSim  

---

## 1. Overview

This repository contains the complete RTL implementation, SystemVerilog verification suite, Quartus Prime FPGA project, timing constraints, and hardware validation artifacts for a **parameterized Synchronous and Asynchronous FIFO IP subsystem** monitored over an **AMBA APB4** status interface on the **Terasic DE10-Standard** board.

Both FIFO cores are implemented from scratch in synthesizable Verilog RTL (no vendor FIFO or bus IP cores are used). To support real-time hardware bring-up and visual inspection alongside full-rate stress testing, the V2 system integrates per-domain **multi-mode demo controllers** (100 MHz / 25 MHz continuous streaming, 2 Hz slow auto-stepping, and push-button single-stepping), hardware BIST pattern generators/checkers, a **4-phase toggle bundled-data CDC snapshot bridge**, an **AMBA APB4 read-only slave** with dynamic wait states, and an autonomous **APB4 polling master** driving on-board LEDs and 7-segment displays.

---

## 2. Project Objectives & Key Features

### Objectives
- Design a reusable, parameterized **Synchronous FIFO** (`fifo_sync`) supporting arbitrary integer depths (`DEPTH >= 2`).
- Design a reusable, parameterized **Dual-Clock Asynchronous FIFO** (`fifo_async`) with Gray-code pointer synchronization across independent write and read clock domains (`DEPTH = 2^N >= 2`).
- Safely transport multi-bit status and error telemetry across clock domains without metastability or word-tearing using Gray-code pointers and a toggle-handshake **CDC Snapshot** bridge (`cdc_snapshot`).
- Expose FIFO occupancy, boundary flags, and BIST error counters through a protocol-compliant **AMBA APB4** slave (`apb_fifo_slave`) and autonomous polling master (`apb_master_fsm`).
- Achieve full timing closure across all Cyclone V PVT corners and validate live APB4 transactions in hardware using **SignalTap II Logic Analyzer**.

### Key Technical Features
- **Registered-Read FIFO Contract:** Strict overflow/underflow protection (`wr_fire = rst_n && wr_en && !full`, `rd_fire = rst_n && rd_en && !empty`) with aligned `rd_data` and `rd_valid` outputs and configurable `AF_LEVEL` / `AE_LEVEL` thresholds.
- **Gray-Code CDC Architecture:** `(AW+1)`-bit binary and registered Gray pointers (`PW = $clog2(DEPTH) + 1 = 5` bits for `DEPTH = 16`), single-bit-transition Gray encoding, 2-FF synchronizers (`SYNCHRONIZER_IDENTIFICATION "FORCED IF ASYNCHRONOUS"`), and conservative Gray-space `full`/`empty` generation.
- **Coherent Remote Telemetry (`cdc_snapshot`):** 23-bit bundled-data 4-phase toggle handshake (`{async_error_count[15:0], async_ae, async_empty, async_r_used_count[4:0]}`) from `clk_slow` (25 MHz) to `clk_fast` (100 MHz), holding source data stable throughout destination capture.
- **AMBA APB4 Status Subsystem:** 32-bit read-only register map (`0x00`–`0x10`), zero-wait-state local reads, automatic `PREADY` wait-state insertion during remote CDC snapshot reads (`0x0C`, `0x10`), defensive `WAIT_AVAILABLE` handling, and `PSLVERR` assertion on write attempts or unaligned/unmapped addresses.
- **Hardware BIST & Interactive V2 Demo Modes:** Incrementing 8-bit `pattern_gen` and 2-state `pattern_checker` with 16-bit saturating error counters, controllable in **Continuous High-Speed**, **2 Hz Slow**, and **Push-Button Single-Step** modes.

---

## 3. Hardware & Software Requirements

| Requirement | Specification |
|---|---|
| **FPGA Board** | Terasic DE10-Standard |
| **FPGA Device** | Cyclone V SoC `5CSXFC6D6F31C6` |
| **FPGA Toolchain** | Intel/Altera Quartus Prime Lite Edition `25.1std.0` (with Cyclone V device support & SignalTap II) |
| **RTL Language** | Verilog-2001 (`rtl/*.v`) |
| **Verification Language** | SystemVerilog IEEE 1800-2012 (`tb/*.sv`, `tb/*.svh`) |
| **Simulators Supported** | Icarus Verilog (`iverilog >= 12.0` with `-g2012`) or Mentor QuestaSim / ModelSim (`tb/run_questa.do`) |
| **Board Clocks** | 50 MHz on-board oscillator (`CLOCK_50`), PLL-generated 100 MHz (`clk_fast`) and 25 MHz (`clk_slow`) |

---

## 4. System Architecture

```mermaid
flowchart LR
    subgraph EXT["DE10-Standard I/O"]
        CLK50["CLOCK_50 (50 MHz)"]
        KEYS["KEY[2:0]<br/>Reset / Step W / Step R"]
        SWS["SW[4:0]<br/>Enables / Select / Modes"]
        LEDS["LEDR[9:0]"]
        HEXS["HEX5..HEX0"]
    end

    subgraph RST_PLL["Clock & Reset Infrastructure"]
        UKEY["reset_sync (u_key)<br/>+ Release Debounce"]
        PLL["Altera PLL (u_pll)<br/>outclk_0: 100 MHz<br/>outclk_1: 25 MHz"]
        FRST["reset_sync (u_fast_reset)"]
        SRST["reset_sync (u_slow_reset)"]
    end

    subgraph FAST["Fast Clock Domain — clk_fast (100 MHz)"]
        IC_F["input_conditioner<br/>(u_sw_fast, u_key_fast)"]
        DEMO_F["demo_controller x3<br/>(sync_w, sync_r, async_w)"]
        SGEN["pattern_gen (u_sync_gen)"]
        SFIFO["fifo_sync (8-bit x 16)<br/>M10K + Binary Ptrs"]
        SCHK["pattern_checker (u_sync_check)"]
        AGEN["pattern_gen (u_async_gen)"]
        AFIFO_W["fifo_async — Write Side<br/>wbin / wgray + rgray_sync"]
        SNAP_D["cdc_snapshot — Dst<br/>(req_toggle / dst_data)"]
        SLV["apb_fifo_slave<br/>(APB4 RO + Wait States)"]
        MST["apb_master_fsm<br/>(1 ms Poller + Cache)"]
        HEXDEC["hex7seg x6"]
    end

    subgraph SLOW["Slow Clock Domain — clk_slow (25 MHz)"]
        IC_S["input_conditioner<br/>(u_sw_slow, u_key_slow)"]
        DEMO_S["demo_controller<br/>(u_demo_async_r)"]
        AFIFO_R["fifo_async — Read Side<br/>rbin / rgray + wgray_sync"]
        ACHK["pattern_checker (u_async_check)"]
        SNAP_S["cdc_snapshot — Src<br/>(held_data[22:0] / ack_toggle)"]
    end

    CLK50 --> UKEY --> PLL
    KEYS --> UKEY
    PLL -->|"clk_fast + locked"| FRST
    PLL -->|"clk_slow + locked"| SRST

    SWS --> IC_F & IC_S
    KEYS --> IC_F & IC_S
    IC_F --> DEMO_F
    IC_S --> DEMO_S

    DEMO_F --> SGEN & SCHK & AGEN
    DEMO_S --> ACHK

    SGEN --> SFIFO --> SCHK
    AGEN --> AFIFO_W
    AFIFO_W <==>|"Gray Pointers + 2-FF Sync"| AFIFO_R
    AFIFO_R --> ACHK

    AFIFO_R & ACHK --> SNAP_S
    SNAP_S <==>|"4-Phase Toggle + 23b Held Bus"| SNAP_D

    SFIFO & SCHK & AFIFO_W & SNAP_D --> SLV
    MST <==>|"AMBA APB4"| SLV
    MST --> LEDS & HEXDEC
    HEXDEC --> HEXS
```

### 4.1 Synchronous FIFO (`rtl/fifo_sync.v`)
- **Parameters:** `WIDTH = 8`, `DEPTH = 16`, `AF_LEVEL = 14` (`DEPTH - 2`), `AE_LEVEL = 2`. Supports any integer `DEPTH >= 2`.
- **Storage & Pointers:** Dual-port synchronous RAM (`mem[0:DEPTH-1]`, inferred as 1 Cyclone V M10K block) indexed by `$clog2(DEPTH)`-bit wrap-around binary pointers `wr_ptr` and `rd_ptr`, plus an exact `$clog2(DEPTH+1)`-bit occupancy counter `used_count`.
- **Transfer Semantics:**
  - `wr_fire = rst_n && wr_en && !full`
  - `rd_fire = rst_n && rd_en && !empty`
  - Simultaneous read and write (`{wr_fire, rd_fire} == 2'b11`) keeps `used_count` unchanged; writes are never accepted when `full == 1` (no write-through) and reads are never accepted when `empty == 1` (no fall-through bypass).
  - Registered read output: `rd_data` and `rd_valid` update on the rising `clk` edge of an accepted read.

### 4.2 Asynchronous FIFO & Gray-Code CDC (`rtl/fifo_async.v`, `rtl/cdc_sync.v`)
- **Parameters:** `WIDTH = 8`, `DEPTH = 16` (power of two `>= 2`), `AF_LEVEL = 14`, `AE_LEVEL = 2`.
- **Pointer Width & Encoding:** `AW = $clog2(DEPTH) = 4`, `PW = AW + 1 = 5` bits. Including one extra MSB distinguishes full wrap-around from empty while addressing `mem[0:DEPTH-1]` with the lower `AW` bits (`wbin[AW-1:0]`, `rbin[AW-1:0]`).
- **Gray Conversion & Synchronization:**
  - Binary-to-Gray: `wgray_next = (wbin_next >> 1) ^ wbin_next` and `rgray_next = (rbin_next >> 1) ^ rbin_next`. Both `wgray` and `rgray` are registered in their source domains before crossing clock boundaries, guaranteeing that at most **one bit** changes per pointer increment.
  - Each 5-bit Gray pointer crosses into the opposite clock domain via `cdc_sync` (`u_wgray_to_r`, `u_rgray_to_w`), a 2-flip-flop synchronizer annotated with `SYNCHRONIZER_IDENTIFICATION "FORCED IF ASYNCHRONOUS"`.
- **Full, Empty & Occupancy Generation:**
  - **Empty (`rd_clk` domain):** `empty <= (rgray_next == wgray_sync)` (asserted `1` on reset).
  - **Full (`wr_clk` domain):** `full <= (wgray_next == (rgray_sync ^ FULL_MASK))`, where `FULL_MASK = {2'b11, {(PW-2){1'b0}}}` (`5'b11000` for `DEPTH = 16`), inverting the top two Gray bits per Clifford Cummings' Gray-code FIFO formulation.
  - **Local Occupancy Estimates:** `w_used_count = wbin - gray2bin(rgray_sync)` and `r_used_count = gray2bin(wgray_sync) - rbin`, driving `almost_full = (w_used_count >= AF_LEVEL)` and `almost_empty = (r_used_count <= AE_LEVEL)`. Because synchronized pointers lag by 2 destination cycles, `full` and `empty` are **pessimistic/conservative** (never allowing overflow or underflow).

### 4.3 Bundled-Data CDC Snapshot Handshake (`rtl/cdc_snapshot.v`)
- Binary multi-bit buses such as `{async_error_count[15:0], async_ae, async_empty, async_r_used_count[4:0]}` (23 bits) cannot be Gray-coded directly.
- `cdc_snapshot` implements a **4-phase toggle-synchronized bundled-data handshake** between `dst_clk` (`clk_fast`, 100 MHz) and `src_clk` (`clk_slow`, 25 MHz):
  1. When `request` pulses in `D_IDLE`, destination flips `req_toggle` and enters `D_WAIT_ACK` (`busy = 1`).
  2. `req_toggle` crosses to `src_clk` via 2-FF `cdc_sync` (`u_req`). Detecting `req_sync != ack_toggle` in `S_IDLE`, the source latches `held_data <= src_data` and advances to `S_ACK`.
  3. One `src_clk` cycle later (`S_ACK`), `ack_toggle <= req_sync` is driven, ensuring `held_data` is already stable for at least one full `src_clk` period (40 ns) plus 2 `dst_clk` synchronizer cycles before acknowledgment arrives.
  4. `ack_toggle` crosses back to `dst_clk` via 2-FF `cdc_sync` (`u_ack`). When `ack_sync == req_toggle`, destination enters `D_CAPTURE` and registers `dst_data <= held_data` with `valid <= 1`.

### 4.4 Clock & Reset Architecture (`rtl/reset_sync.v`, `ip/fifo_pll/`)
- **Reference Domain (`CLOCK_50`, 50 MHz):** Always-running oscillator synchronizes `KEY[0]` (`u_key`) and qualifies reset release only after `RESET_DEBOUNCE_CYCLES` (`500,000` cycles = 10 ms) of uninterrupted button release (`release_ok`).
- **PLL (`fifo_pll`, Altera PLL v25.1):** Integer-N PLL (`VCO = 300 MHz`) driven by `CLOCK_50` (`rst = !release_ok`), generating `outclk_0 = 100.0 MHz` (`clk_fast`, 50% duty, 0 ps phase) and `outclk_1 = 25.0 MHz` (`clk_slow`, 50% duty, 0 ps phase) plus `locked`.
- **Coordinated Domain Resets:** `common_arst_n = release_ok && pll_locked` drives two 2-stage reset bridges (`u_fast_reset`, `u_slow_reset`) providing asynchronous assertion and synchronous deassertion (`fast_rst_n`, `slow_rst_n`) to both FIFO domains simultaneously.

---

## 5. AMBA APB4 Register Map & FSMs

### 5.1 Read-Only Register Map (`rtl/apb_fifo_slave.v`)
All registers are 32-bit word-aligned and read-only (`PCLK = clk_fast = 100 MHz`, `ADDR_WIDTH = 8`, `DATA_WIDTH = 32`). Unused bits read as `0`.

| Offset | Register Name | Bit Fields | Reset Value (Master Cache) | Access Latency | Description |
|---|---|---|---|---|---|
| `0x00` | `SYNC_STATUS` | `[4:0]` `sync_used_count` (zero-extended in `[15:0]`)<br/>`[16]` `sync_full`<br/>`[17]` `sync_empty`<br/>`[18]` `sync_almost_full`<br/>`[19]` `sync_almost_empty` | `0x000A0000` | 0 wait states (2 `PCLK` cycles) | Synchronous FIFO occupancy and status flags (`clk_fast` local) |
| `0x04` | `SYNC_ERROR` | `[15:0]` `sync_error_count` | `0x00000000` | 0 wait states (2 `PCLK` cycles) | Synchronous BIST pattern checker saturating error count |
| `0x08` | `ASYNC_W_STATUS` | `[4:0]` `async_w_used_count` (zero-extended in `[15:0]`)<br/>`[16]` `async_full`<br/>`[18]` `async_almost_full` | `0x00000000` | 0 wait states (2 `PCLK` cycles) | Asynchronous FIFO write-domain occupancy and flags (`clk_fast` local) |
| `0x0C` | `ASYNC_R_STATUS` | `[4:0]` `remote_used` (`async_r_used_count`)<br/>`[17]` `remote_empty`<br/>`[19]` `remote_almost_empty` | `0x000A0000` | Dynamic wait states (`PREADY=0` until `snapshot_valid`) | Asynchronous FIFO read-domain occupancy and flags via `cdc_snapshot` |
| `0x10` | `ASYNC_ERROR` | `[15:0]` `remote_errors` (`async_error_count`) | `0x00000000` | Dynamic wait states (`PREADY=0` until `snapshot_valid`) | Asynchronous BIST pattern checker error count via `cdc_snapshot` |

**Protocol Error Handling (`PSLVERR`):**
- Any write attempt (`PWRITE == 1`, regardless of `PSTRB` or `PPROT`) is rejected without modifying internal state and terminates with `PREADY = 1, PSLVERR = 1`.
- Any read to an unaligned address (e.g., `0x01`) or unmapped offset (`>= 0x14`) terminates with `PRDATA = 0, PREADY = 1, PSLVERR = 1`.

### 5.2 Key Finite State Machines
1. **`apb_fifo_slave` (`IDLE` → `WAIT_AVAILABLE` → `WAIT_SNAPSHOT` → `RESPOND`):**
   - Samples `PADDR`/`PWRITE` during APB `SETUP` (`PSEL && !PENABLE`).
   - Local registers (`0x00`, `0x04`, `0x08`) and invalid/write accesses transition directly to `RESPOND`, asserting `PREADY = 1` on the first `ACCESS` cycle.
   - Remote registers (`0x0C`, `0x10`) check `snapshot_busy`: if busy, enter `WAIT_AVAILABLE` until idle; otherwise pulse `snapshot_request` and hold `PREADY = 0` in `WAIT_SNAPSHOT` until `snapshot_valid == 1`, then latch `PRDATA` and complete in `RESPOND`.
2. **`apb_master_fsm` (`IDLE` → `SETUP` → `ACCESS`):**
   - Waits `POLL_CYCLES = 100,000` cycles (1 ms at 100 MHz) in `IDLE`, executes a single read transfer (`PWRITE = 0, PSTRB = 4'b0000`), caches `PRDATA` into the corresponding status shadow register, latches a sticky `bus_error` if `PSLVERR` occurs, and advances `PADDR` cyclically (`0x00 → 0x04 → 0x08 → 0x0C → 0x10 → 0x00`).
3. **`pattern_gen` (`PAUSE` ↔ `RUN`) & `pattern_checker` (`WAIT_DATA` ↔ `CHECK_DATA`):**
   - `pattern_gen` writes an incrementing 8-bit counter (`0x00, 0x01, ..., 0xFF, 0x00`) whenever `state == RUN && enable && !full`, stalling cleanly without skipping values when `full == 1`.
   - `pattern_checker` issues `rd_en` in `WAIT_DATA` when `enable && !empty`, then transitions to `CHECK_DATA` to await `rd_valid` on the next clock edge (maximum throughput of 1 word per 2 cycles), incrementing a saturating 16-bit `error_count` (`0xFFFF` max) on mismatch. Even if `enable` drops mid-read, `CHECK_DATA` completes verification of the in-flight word.
4. **`demo_controller` (V2 Pacing Logic):**
   - Priority-encoded mode selection: `mode = manual_mode ? 2 : (slow_mode ? 1 : 0)`.
   - Latches a `pending` request on rising button edge (`mode == 2`) or periodic `tick` (`mode == 1` with `continuous_en == 1`) when `!blocked`, holding `enable` asserted until `accepted` (`wr_en` or `rd_en` fires) so `pattern_gen` can complete its `PAUSE → RUN` startup cycle cleanly.

---

## 6. DE10-Standard Pin Mapping & Demo Modes

### 6.1 Inputs (`CLOCK_50`, `SW[4:0]`, `KEY[2:0]`)

| Signal | FPGA Pin | Polarity | Function |
|---|---|---|---|
| `CLOCK_50` | `PIN_AF14` | Rising edge | 50 MHz reference clock input |
| `KEY[0]` | `PIN_AJ4` | Active-low | Master system reset (immediate assertion, 10 ms debounced release) |
| `KEY[1]` | `PIN_AK4` | Active-low | Manual single-step **Write** trigger (active when `SW[4] = 1`) |
| `KEY[2]` | `PIN_AA14` | Active-low | Manual single-step **Read** trigger (active when `SW[4] = 1`) |
| `SW[0]` | `PIN_AB30` | Active-high | Write enable (Continuous in High-Speed mode; gated at 2 Hz in Slow mode) |
| `SW[1]` | `PIN_Y27` | Active-high | Read enable (Continuous in High-Speed mode; gated at 2 Hz in Slow mode) |
| `SW[2]` | `PIN_AB28` | Active-high | Display target select: `0` = **Synchronous FIFO**, `1` = **Asynchronous FIFO** |
| `SW[3]` | `PIN_AC30` | Active-high | **Slow Mode** enable (2 Hz auto-step when `SW[4] = 0`) |
| `SW[4]` | `PIN_W25` | Active-high | **Manual Mode** enable (overrides `SW[3]`; step with `KEY[1]` / `KEY[2]`) |

### 6.2 Outputs (`LEDR[9:0]`, `HEX5..HEX0`)

| Output | FPGA Pins | Function |
|---|---|---|
| `LEDR[0]` | `PIN_AA24` | **Full** flag (`SYNC_STATUS[16]` when `SW[2]=0`; `ASYNC_W_STATUS[16]` when `SW[2]=1`) |
| `LEDR[1]` | `PIN_AB23` | **Empty** flag (`SYNC_STATUS[17]` when `SW[2]=0`; `ASYNC_R_STATUS[17]` when `SW[2]=1`) |
| `LEDR[2]` | `PIN_AC23` | **Almost Full** (`>= 14`) (`SYNC_STATUS[18]` or `ASYNC_W_STATUS[18]`) |
| `LEDR[3]` | `PIN_AD24` | **Almost Empty** (`<= 2`) (`SYNC_STATUS[19]` or `ASYNC_R_STATUS[19]`) |
| `LEDR[4]` | `PIN_AG25` | **Run / PLL Locked** (`fast_rst_n` released after PLL lock) |
| `LEDR[5]` | `PIN_AF25` | **Data Error Non-Zero** (`|disp_err` for selected FIFO) |
| `LEDR[6]` | `PIN_AE24` | Debounced `SW[0]` (Write Enable echo) |
| `LEDR[7]` | `PIN_AF24` | Debounced `SW[1]` (Read Enable echo) |
| `LEDR[8]` | `PIN_AB22` | Debounced `SW[2]` (`0` = Sync FIFO selected, `1` = Async FIFO selected) |
| `LEDR[9]` | `PIN_AC22` | **Sticky APB Bus Error** (`bus_error` latched on `PSLVERR`) |
| `HEX5:HEX4` | Active-low 7-seg | **2-Digit Hex Occupancy** (`00`–`10` hex for 0–16 words; shows `SYNC_STATUS[7:0]` or `ASYNC_W_STATUS[7:0]`) |
| `HEX3:HEX0` | Active-low 7-seg | **4-Digit Hex Error Count** (`0000`–`FFFF` from `SYNC_ERROR[15:0]` or `ASYNC_ERROR[15:0]`) |

### 6.3 Operating the Three Demo Modes
1. **Manual Single-Step Mode (`SW[4] = 1`):**
   - Press `KEY[0]` once to reset (`HEX5:HEX4 = 00`, `HEX3:HEX0 = 0000`, `LEDR[1] = 1` Empty, `LEDR[3] = 1` Almost Empty, `LEDR[4] = 1` Run).
   - Press `KEY[1]` repeatedly to write one word per press (`01 → 02 → 03` clears `AE`, `... → 0E` asserts `AF`, `0F → 10` asserts `Full`; extra presses at `10` are safely blocked).
   - Press `KEY[2]` repeatedly to read and verify one word per press (`10 → 0F → ... → 00`, keeping `HEX3:HEX0 = 0000`). Toggle `SW[2]` at any point to inspect either Sync or Async FIFO.
2. **Slow 2 Hz Auto-Step Mode (`SW[4] = 0, SW[3] = 1`):**
   - Set `SW[0] = 1, SW[1] = 0` to watch the FIFO fill automatically at 2 words/second (`FAST_HZ/2 = 50,000,000` cycles; `SLOW_HZ/2 = 12,500,000` cycles).
   - Set `SW[0] = 0, SW[1] = 1` to watch the FIFO drain at 2 words/second.
3. **High-Speed Continuous Stress Mode (`SW[4] = 0, SW[3] = 0`):**
   - Set `SW[0] = 1, SW[1] = 1` to stream millions of incrementing words/sec concurrently across both the 100 MHz Synchronous FIFO and the 100 MHz → 25 MHz Asynchronous FIFO, confirming `HEX3:HEX0 = 0000` (`LEDR[5] = 0`) and `LEDR[9] = 0`.

---

## 7. Repository Structure

```text
DSD_Synchronous-and-Asynchronous-FIFO-IP/
├── README.md                                     # Project documentation
├── .gitignore                                    # Quartus & simulator ignore rules
├── rtl/                                          # Synthesizable Verilog-2001 RTL
│   ├── fifo_sync.v                               # Parameterized synchronous FIFO
│   ├── fifo_async.v                              # Parameterized dual-clock Gray-code FIFO
│   ├── cdc_sync.v                                # 2-FF synchronizer with Altera CDC attribute
│   ├── cdc_snapshot.v                            # 4-phase toggle bundled-data CDC bridge
│   ├── reset_sync.v                              # Async-assert, sync-release reset bridge
│   ├── input_conditioner.v                       # Per-bit 2-FF sync + saturating debouncer
│   ├── pattern_gen.v                             # Incrementing 8-bit BIST generator
│   ├── pattern_checker.v                         # Incrementing 8-bit BIST checker
│   ├── demo_controller.v                         # V2 manual / 2 Hz slow / continuous pacer
│   ├── apb_fifo_slave.v                          # AMBA APB4 read-only status slave
│   ├── apb_master_fsm.v                          # Autonomous 1 kHz APB4 polling master
│   ├── hex7seg.v                                 # Active-low 7-segment hex decoder
│   └── fifo_system_top.v                         # DE10-Standard top-level integration
├── tb/                                           # SystemVerilog testbenches & scripts
│   ├── apb_bfm.svh                               # APB4 bus functional model tasks
│   ├── assertions.sv                             # Procedural APB4 assertions + optional SVA
│   ├── fifo_pll_model.v                          # Behavioral PLL stand-in (simulation only)
│   ├── run_iverilog.sh                           # Icarus Verilog regression runner
│   ├── run_questa.do                             # QuestaSim / ModelSim batch script (with SVA)
│   ├── tb_fifo_sync.sv                           # Sync FIFO directed + 2000-cycle random TB
│   ├── tb_fifo_async.sv                          # Async FIFO multi-ratio + Gray-code check TB
│   ├── tb_pattern.sv                             # Pattern generator & saturating checker TB
│   ├── tb_cdc_snapshot.sv                        # Multi-bit CDC snapshot coherence TB
│   ├── tb_apb_fifo_slave.sv                      # APB4 slave registers, waits & PSLVERR TB
│   ├── tb_apb_master_fsm.sv                      # APB4 polling master & sticky error TB
│   ├── tb_support.sv                             # Reset sync, debouncer & HEX7SEG TB
│   ├── tb_fifo_system.sv                         # Full-chip V1/V2 continuous system TB
│   └── tb_fifo_demo.sv                           # V2 manual, slow & continuous demo modes TB
├── ip/
│   └── fifo_pll/                                 # Quartus Altera PLL IP v25.1 (50->100/25 MHz)
├── quartus/                                      # Quartus Prime 25.1 project & constraints
│   ├── DSD_Midterm_T7.qpf                        # Quartus project file
│   ├── DSD_Midterm_T7.qsf                        # Cyclone V device, DE10 pins & SignalTap setup
│   ├── DSD_Midterm_T7.sdc                        # Synopsys Design Constraints (clocks, I/O, skew)
│   ├── fifo_debug.stp                            # SignalTap II Logic Analyzer configuration
│   └── output_files/                             # Compiled bitstream (.sof) & Quartus reports
├── results/
│   ├── simulation/                               # Saved regression logs & summary outputs
│   ├── hardware/                                 # SignalTap II CSV capture & waveform plot
│   └── timing/                                   # V1 baseline, V2 pre-STP & V2 post-STP STA/fit
└── docs/                                         # Project documentation notes
```

---

## 8. Simulation, Synthesis & Programming Instructions

### 8.1 Functional Simulation (macOS / Linux — Icarus Verilog)
Ensure Icarus Verilog (`iverilog >= 12.0` with SystemVerilog `-g2012` queue support) is installed:
```bash
# Run the 13-case core & system regression suite from repository root
bash tb/run_iverilog.sh

# Run the V2 multi-mode demo controller testbench
iverilog -g2012 -I tb -s tb_fifo_demo -o results/simulation/tb_fifo_demo.vvp \
  rtl/*.v tb/fifo_pll_model.v tb/assertions.sv tb/tb_fifo_demo.sv
vvp results/simulation/tb_fifo_demo.vvp
```
> **Important:** `tb/fifo_pll_model.v` is a behavioral simulation model only; never add it to Quartus synthesis (Quartus uses `ip/fifo_pll/fifo_pll.qip`).

### 8.2 Simulation with Concurrent SVA (QuestaSim / ModelSim)
```bash
vsim -c -do tb/run_questa.do
```
`run_questa.do` defines `+define+ENABLE_SVA`, enabling concurrent SystemVerilog `assert property` checks in `tb/assertions.sv` in addition to the portable procedural APB4 protocol checks that run in all simulators.

### 8.3 Quartus Compilation
1. Open `quartus/DSD_Midterm_T7.qpf` in **Quartus Prime Lite 25.1** (Cyclone V device support installed).
2. Confirm top-level entity is `fifo_system_top` and target device is `5CSXFC6D6F31C6`. All RTL (`../rtl/*.v`), PLL IP (`../ip/fifo_pll/fifo_pll.qip`), SDC (`DSD_Midterm_T7.sdc`), and SignalTap (`fifo_debug.stp`) paths are relative to `quartus/`.
3. Run **Processing → Start Compilation** (or `quartus_sh --flow compile DSD_Midterm_T7` inside `quartus/`).
4. Review generated reports under `quartus/output_files/` (`.fit.summary`, `.sta.summary`, `.sta.rpt`).

### 8.4 Programming the Terasic DE10-Standard Board
1. Connect the DE10-Standard **USB-Blaster II** port to the host PC and power on the board (ensure MSEL switches are in standard JTAG/AS configuration).
2. Open **Tools → Programmer** in Quartus Prime (or load `quartus/output_files/DSD_Midterm_T7.cdf`).
3. Select hardware **DE-SoC [USB-1]**, attach `quartus/output_files/DSD_Midterm_T7.sof` to the `5CSXFC6D6` device on the JTAG chain (bypassing `SOCVHPS` if auto-detected), check **Program/Configure**, and click **Start**.
4. For live on-chip bus capture, open `quartus/fifo_debug.stp` in **Tools → SignalTap Logic Analyzer**, verify the JTAG connection matches the programmed `.sof`, and click **Autorun Analysis**.

---

## 9. Verification Results & Coverage Summary

All 13 regression test cases in `results/simulation/summary.txt` and `results/simulation/final_regression.txt` passed with zero protocol or scoreboard errors:

| Test Case | Top Testbench | Configuration | Recorded Log Result (`results/simulation/`) | Verified Features |
|---|---|---|---|---|
| `sync_default` | `tb_fifo_sync` | `WIDTH=8, DEPTH=16` | `PASS` (`writes=999, reads=998, blocked_w=15, blocked_r=79, both=464, AF=69, AE=205`) | FIFO ordering, full/empty block, simultaneous R/W, AF/AE, mid-stream reset, 2000 random steps |
| `sync_alt` | `tb_fifo_sync` | `WIDTH=12, DEPTH=10` | `PASS` (`writes=980, reads=979, blocked_w=28, blocked_r=86, both=456, AF=209, AE=253`) | Non-power-of-two `DEPTH=10` pointer wrap-around & parameterization |
| `async_default` | `tb_fifo_async` | `WIDTH=8, DEPTH=16`, `W=10ns, R=27ns` | `PASS` (`writes=401, reads=400, blocked_w=599, blocked_r=670, AF=2001, AE=1317`) | Fast-write / slow-read CDC, `$onehot0` Gray transitions, overflow/underflow block, settled counts |
| `async_reader_fast` | `tb_fifo_async` | `WIDTH=8, DEPTH=16`, `W=23ns, R=10ns` | `PASS` (`writes=464, reads=463, blocked_w=573, blocked_r=601, AF=1131, AE=2072`) | Slow-write / fast-read asynchronous clock ratio |
| `async_similar` | `tb_fifo_async` | `WIDTH=8, DEPTH=16`, `W=11ns, R=13ns` | `PASS` (`writes=884, reads=883, blocked_w=165, blocked_r=184, AF=930, AE=390`) | Plesiochronous / near-equal clock periods with sliding phase relationship |
| `async_alt` | `tb_fifo_async` | `WIDTH=12, DEPTH=8`, `W=10ns, R=27ns` | `PASS` (`writes=385, reads=384, blocked_w=607, blocked_r=670, AF=2022, AE=1321`) | Alternate data width and power-of-two depth |
| `async_depth2` | `tb_fifo_async` | `WIDTH=8, DEPTH=2`, `W=10ns, R=27ns` | `PASS` (`writes=224, reads=223, blocked_w=762, blocked_r=819, AF=2012, AE=1867`) | Minimum boundary `DEPTH=2` (`AF=1, AE=1`) Gray-code corner case |
| `tb_pattern` | `tb_pattern` | `WIDTH=8, ERR_WIDTH=3` | `PASS` | Generator stall on `full`, checker 2-cycle handshake, saturating error count (`7/7`) |
| `tb_cdc_snapshot` | `tb_cdc_snapshot` | `WIDTH=23`, `src=38ns, dst=10ns` | `PASS` (50 back-to-back snapshots) | Multi-bit word coherence across asynchronous clocks under changing source data |
| `tb_apb_fifo_slave` | `tb_apb_fifo_slave` | APB4 + `cdc_snapshot` + `apb_assertions` | `PASS` (`reads=11, writes_rejected=16, invalid=30, wait_transfers=4`) | All 5 RO registers, remote wait states, all 16 `PSTRB` writes rejected (`PSLVERR`), invalid/unaligned reads, back-to-back APB transfers |
| `tb_apb_master_fsm` | `tb_apb_master_fsm` | `POLL_CYCLES=1` + `apb_assertions` | `PASS` (`transfers=15`) | 5-register cyclic polling, random `0..5` slave wait states, sticky `bus_error` retention |
| `tb_support` | `tb_support` | `DEBOUNCE_CYCLES=3` | `PASS` | Async reset assertion / 2-cycle sync release, bounce glitch filtering, `hex7seg` decode |
| `tb_fifo_system` | `tb_fifo_system` | Top-level + PLL model + `apb_assertions` | `PASS` | Full-chip reset, sync/async fill, drain, continuous concurrent traffic, LEDs/HEX, zero errors |

- **Protocol Assertions Execution:** `apb_assertions` (`tb/assertions.sv`) is instantiated in `tb_apb_fifo_slave`, `tb_apb_master_fsm`, and `tb_fifo_system`. Its procedural `always @(posedge PCLK)` checks actively verify APB4 `SETUP → ACCESS` ordering, control/address stability across wait states, `PSLVERR` qualification with `PSEL && PENABLE && PREADY`, and `PSTRB == 0` on reads during every Icarus Verilog run.
- **Additional V2 Testbench & Hardware Validation:** `tb/tb_fifo_demo.sv` provides dedicated verification of V2 manual button stepping (`KEY[1]`/`KEY[2]`), 2 Hz slow mode (`SW[3]`), and continuous mode (`SW[4:3]=00`), and the project owner reported **18/18 PASS** across V2 on-board DE10-Standard hardware tests.

---

## 10. FPGA Resource Utilization (`5CSXFC6D6F31C6`)

To distinguish core design area from on-chip JTAG logic analyzer instrumentation, the table below compares the **V1 pre-SignalTap baseline** (`results/timing/v1_baseline/DSD_Midterm_T7.fit.summary`) against the **final V2 post-SignalTap bitstream build** (`quartus/output_files/DSD_Midterm_T7.fit.rpt`):

| Resource | V1 Baseline (Pre-SignalTap) | V2 Final Total (Post-SignalTap) | V2 User Logic Only | SignalTap II + JTAG Hub Overhead | Device Capacity (`5CSXFC6D6F31C6`) |
|---|---|---|---|---|---|
| **Logic Utilization (ALMs)** | `277` (`< 1%`) | `766` (`2%`) | `~460.0` | `305.5` (`241.5` STP + `64.0` SLD Hub) | `41,910` |
| **Combinational ALUTs** | — | `1,094` | `770` | `324` (`235` STP + `89` SLD Hub) | — |
| **Dedicated Logic Registers** | `499` | `1,521` | `800` | `721` (`625` STP + `96` SLD Hub) | `83,820` |
| **Block Memory Bits** | `256` (`< 1%`) | `46,336` (`< 1%`) | `256` (`128` Sync + `128` Async) | `46,080` (`1024 x 45` capture buffer) | `5,662,720` |
| **M10K RAM Blocks** | `2` (`< 1%`) | `7` (`1%`) | `2` (`1` Sync + `1` Async) | `5` | `553` |
| **I/O Pins** | `57` (`11%`) | `61` (`12%`) | `61` | `0` (uses dedicated JTAG pins) | `499` |
| **PLLs** | `1` (`7%`) | `1` (`7%`) | `1` (`u_pll`) | `0` | `15` |
| **DSP Blocks** | `0` (`0%`) | `0` (`0%`) | `0` | `0` | `112` |

### Key Entity Breakdown (V2 Final Fitter Report)
- `fifo_sync:u_sync_fifo`: `22.3` ALMs, `40` registers, `1` M10K (`128` bits).
- `fifo_async:u_async_fifo`: `29.3` ALMs, `57` registers (including `23` synchronizer flip-flops), `1` M10K (`128` bits).
- `cdc_snapshot:u_snapshot`: `14.8` ALMs, `57` registers (`23` `held_data` + `23` `dst_data` + handshake/sync registers).
- `apb_fifo_slave:u_apb_slave`: `30.2` ALMs, `29` registers.
- `apb_master_fsm:u_apb_master`: `37.8` ALMs, `87` registers.
- `demo_controller` (x4 instances): `69.9` ALMs, `98` registers total.

---

## 11. Timing & CDC Analysis

### 11.1 Final V2 Post-SignalTap Timing Closure (`quartus/output_files/DSD_Midterm_T7.sta.rpt`)
Compiled on `Wed Dec 2 15:47:59 2026` with **0 setup, hold, recovery, removal, or pulse-width violations (`TNS = 0.000`) across all four Cyclone V timing corners** (`Slow 1100mV 85C`, `Slow 1100mV 0C`, `Fast 1100mV 85C`, `Fast 1100mV 0C`):

| Clock Domain | Target Freq | Slow 85C Fmax | Slow 85C Setup Slack | Slow 85C Hold Slack | Fast 0C Hold Slack | Slow 85C Recovery / Removal |
|---|---|---|---|---|---|---|
| `clk_fast` (`outclk_0`) | `100.0 MHz` (`10.0 ns`) | **`176.68 MHz`** | `+4.340 ns` | `+0.330 ns` | `+0.153 ns` | `+4.653 ns` / `+1.512 ns` |
| `clk_slow` (`outclk_1`) | `25.0 MHz` (`40.0 ns`) | **`196.93 MHz`** | `+6.743 ns` | `+0.283 ns` | `+0.155 ns` | `+14.446 ns` / `+1.657 ns` |
| `CLOCK_50` | `50.0 MHz` (`20.0 ns`) | **`341.06 MHz`** | `+17.068 ns` | `+0.232 ns` | `+0.127 ns` | `+18.588 ns` / `+0.564 ns` |
| `altera_reserved_tck` (JTAG) | `30.0 MHz` (`33.3 ns`) | **`58.53 MHz`** | `+8.124 ns` | `+0.299 ns` | `+0.122 ns` | `+30.143 ns` / `+0.898 ns` |

### 11.2 Pre-SignalTap V2 & CDC Verification Summary (`results/timing/v2_pre_signaltap/`)
Prior to SignalTap insertion, targeted TimeQuest audits (`setup_report.txt`, `hold_report.txt`, `cdc_registers.txt`) and project-owner TimeQuest checks established:
- **Pre-SignalTap V2 Worst-Case Slacks (Slow 1100mV 85C):** Setup `+3.721 ns` (`setup_report.txt`), Hold `+0.224 ns` (`hold_report.txt`), plus previously reported Recovery `+4.635 ns` and Removal `+0.764 ns`.
- **SDC Constraint Coverage (`DSD_Midterm_T7.sdc`):**
  - `0` unconstrained clocks; `0` unconstrained user I/O ports in final post-SignalTap STA (false paths applied strictly to mechanical inputs' first synchronizer stages, `KEY[0]` async reset synchronizer input, and human-facing LED/HEX outputs; no blanket `set_clock_groups -asynchronous` masks internal logic).
  - **Gray-Code Pointer Skew (`set_max_skew 9.000`):** Constrained to 90% of the 10 ns fast clock period on both `*u_async_fifo|wgray[*]* → *u_wgray_to_r|stage1[*]` and `*u_async_fifo|rgray[*]* → *u_rgray_to_w|stage1[*]`. Previously reported TimeQuest max-skew slacks: **`+7.748 ns`** (write-to-read) and **`+7.900 ns`** (read-to-write).
  - **CDC Snapshot Payload (`cdc_registers.txt`):** Verified `23` source registers (`held_data[22:0]`) and `23` destination registers (`dst_data[22:0]`) retaining full setup/hold checks across the related PLL domains (previously reported targeted snapshot setup slack **`+6.855 ns`**, hold slack **`+0.441 ns`**, `0` violations across all 23 paths).
  - **Metastability Analysis (`DSD_Midterm_T7.sta.rpt`):** `34` synchronizer chains recognized, achieving a calculated **Worst-Case and Typical MTBF > `10^9` years** (`3.15e+16` seconds).

---

## 12. SignalTap II Hardware Capture

On-chip APB4 bus activity was captured directly from the Cyclone V FPGA using `quartus/fifo_debug.stp` (`acq_clk = clk_fast = 100 MHz`, `10 ns` per sample, `1024`-sample buffer) and exported to [`results/hardware/fifo_debug.csv`](results/hardware/fifo_debug.csv).

![APB read of SYNC_STATUS — FPGA SignalTap capture](results/hardware/signaltap_apb_sync_status.png)

### Hardware Capture Analysis (`fifo_debug.csv`, Samples `5120 ns`–`5140 ns`)
| Time (`ns`) | Phase | `PSEL` | `PENABLE` | `PREADY` | `PWRITE` | `PSLVERR` | `PADDR` | `PRDATA` | Decoded Hardware State |
|---|---|---|---|---|---|---|---|---|---|
| `5110` | `IDLE` | `0` | `0` | `0` | `0` | `0` | `0x00` | `0x00000000` | Master polling counter expires |
| `5120` | `SETUP` | `1` | `0` | `0` | `0` | `0` | `0x00` | `0x00000000` | `SYNC_STATUS` selected (`PWRITE=0`) |
| `5130` | `ACCESS` | `1` | `1` | `1` | `0` | `0` | `0x00` | **`0x00050010`** | Zero-wait read completes: `count = 0x0010` (**16**), `full = 1` (`bit 16`), `empty = 0` (`bit 17`), `AF = 1` (`bit 18`), `AE = 0` (`bit 19`) |
| `5140` | `IDLE` | `0` | `0` | `0` | `0` | `0` | `0x04` | `0x00050010` | Bus returns idle; master advances `PADDR` to `0x04` (`SYNC_ERROR`) |

---

## 13. Known Limitations

1. **Non-Atomic Multi-Register Polling:** Individual APB reads to `ASYNC_W_STATUS` (`0x08`), `ASYNC_R_STATUS` (`0x0C`), and `ASYNC_ERROR` (`0x10`) occur sequentially ~1 ms apart (`POLL_CYCLES = 100,000`). While each 23-bit `cdc_snapshot` payload is internally coherent, separate APB reads do not represent a single simultaneous cross-domain freeze when traffic is actively flowing.
2. **Board Display Occupancy Selection (`HEX5:HEX4`):** In `fifo_system_top.v`, when `SW[2] = 1` (Asynchronous FIFO selected), `HEX5:HEX4` displays `async_w_status[7:0]` (write-domain occupancy estimate), while `LEDR[1]`/`LEDR[3]` reflect `async_r_status` (`empty`/`almost_empty`) via `cdc_snapshot`. Once traffic pauses, both `w_used_count` and `r_used_count` converge identically.
3. **Pattern Checker Read Cadence:** `pattern_checker` alternates between `WAIT_DATA` and `CHECK_DATA` to await registered `rd_valid`, consuming at most 1 word every 2 clock cycles (50 MB/s at 100 MHz, 12.5 MB/s at 25 MHz), whereas `pattern_gen` can write 1 word per cycle until `full` throttles it.
4. **Coordinated Reset Requirement:** Both `wr_rst_n` and `rd_rst_n` of `fifo_async` and `cdc_snapshot` must be asserted together (`common_arst_n = release_ok && pll_locked`); independent single-side reset is intentionally unsupported because resetting one Gray pointer while the other remains non-zero invalidates pointer distance.
5. **Post-SignalTap Skew Report Export:** While `DSD_Midterm_T7.sdc` enforces `set_max_skew 9.000` during the final post-SignalTap compilation (`0` timing violations in `DSD_Midterm_T7.sta.rpt`), standalone `report_max_skew` text exports were not separately saved to disk during the final Windows/Parallels Quartus run; the `+7.748 ns` / `+7.900 ns` skew slacks and `+6.855 ns` / `+0.441 ns` snapshot path slacks reflect the project owner's interactive TimeQuest verification.

---

## 14. Troubleshooting

- **`iverilog` syntax error on queues (`word_t q[$]`) or `$onehot0`:** Use Icarus Verilog `12.0` or `13.0+` and always pass `-g2012` (handled automatically by `tb/run_iverilog.sh`).
- **Quartus synthesis conflict on `fifo_pll`:** Never add `tb/fifo_pll_model.v` to the Quartus project (`DSD_Midterm_T7.qsf`). Quartus synthesizes `ip/fifo_pll/fifo_pll.qip`.
- **USB-Blaster II shows two devices on DE10-Standard (`SOCVHPS` + `5CSXFC6D6`):** Attach `DSD_Midterm_T7.sof` strictly to the FPGA fabric (`5CSXFC6D6`), leaving `SOCVHPS` unprogrammed/bypassed (or open `quartus/output_files/DSD_Midterm_T7.cdf`).
- **SignalTap reports "Invalid JTAG configuration" or "Program the device to continue":** Ensure `quartus/output_files/DSD_Midterm_T7.sof` (compiled with `ENABLE_SIGNALTAP ON`) is programmed onto the board before clicking Autorun Analysis in `fifo_debug.stp`.

---

## 15. References

1. Clifford E. Cummings, *"Simulation and Synthesis Techniques for Asynchronous FIFO Design,"* SNUG San Jose, 2002.
2. ARM IHI 0024C, *AMBA APB Protocol Specification v2.0 (APB4)*.
3. Intel/Altera Corporation, *Cyclone V Device Handbook* & *Quartus Prime Timing Analyzer Cookbook* (CDC Synchronizer Identification & `set_max_skew` guidelines).
4. Terasic Inc., *DE10-Standard User Manual* (Pin assignments for Cyclone V `5CSXFC6D6F31C6`).

---

## 16. Vendor IP & AI Assistance Disclosure

- **Vendor IP Disclosure:** Intel/Altera **PLL FPGA IP (`altera_pll` v25.1)** (`ip/fifo_pll/`) is used solely for clock generation (`50 MHz → 100 MHz / 25 MHz`), and **SignalTap II (`sld_signaltap`)** is used for on-chip JTAG logic analysis. All FIFO cores (`fifo_sync`, `fifo_async`), Gray-code pointer logic, 2-FF synchronizers (`cdc_sync`), bundled-data CDC snapshot (`cdc_snapshot`), pattern generators/checkers, demo controllers, and AMBA APB4 master/slave controllers are implemented in custom Verilog RTL.
- **AI Assistance Declaration:** In accordance with course academic integrity rules, AI assistance was used during draft scaffolding, verification testbench organization, timing/CDC constraint review, and repository documentation formatting. All RTL designs, Quartus hardware integration, simulation regressions, TimeQuest timing checks, and DE10-Standard on-board hardware tests were reviewed, verified, and validated on physical FPGA hardware by the project author(s).
