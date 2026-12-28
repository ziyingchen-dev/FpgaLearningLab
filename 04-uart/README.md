# Chapter 04 - UART Transmit / Receive / Loopback

## Overview

UART is an asynchronous serial interface. This chapter implements the basic 8N1 transmitter and receiver, then combines them in an internal loopback exercise.

Topics: baud timing, start/data/stop bits, least-significant-bit-first transmission, finite-state machines, testbenches, waveform verification.

---

## Directory Structure

```text
04-uart/
├─ rtl/
│  ├─ uart_tx.v
│  ├─ uart_rx.v
│  └─ uart_loopback.v
├─ tb/
│  ├─ uart_tx_tb.v
│  ├─ uart_rx_tb.v
│  └─ uart_loopback_tb.v
├─ sim/
│  ├─ uart_tx_tb
│  ├─ uart_tx.vcd
│  ├─ uart_rx_tb
│  ├─ uart_rx.vcd
│  ├─ uart_loopback_tb
│  └─ uart_loopback.vcd
├─ images/
│  └─ uart_tx_frame.svg
└─ README.md
```

---

## Learning Order

Read and practice this chapter in the following order:

1. **Wire frame:** learn idle, start, data and stop bits.
2. **Baud timing:** understand `CLKS_PER_BIT`, bit period and bit rate.
3. **TX:** implement the transmit state timeline and handshake.
4. **RX:** implement start detection, midpoint sampling and stop checking.
5. **Loopback:** connect TX to RX and verify the full byte round trip.
6. **Real-system design:** map the local handshake to vendor UART IP, CPU buses, FIFOs and interrupts.

The frame and timing sections describe the serial wire. The TX/RX and handshake sections describe the RTL and surrounding logic.

---

## Design

The transmitter accepts a byte when `tx_start` is high while it is idle. It sends a low start bit, eight data bits least-significant-bit first, and a high stop bit. The serial output `tx` stays high while idle.

```text
                    +------------------+
      clk      ---->|                  |-----> tx
      rst_n    ---->|     UART TX      |-----> busy
      tx_start ---->|   state machine  |-----> tx_done
      tx_data  ---->|                  |
                    +------------------+
```

### Signal Table

| Signal | Dir | Description |
|--------|-----|-------------|
| `clk` | in | FPGA logic clock |
| `rst_n` | in | Active-low reset |
| `tx_start` | in | Request to send `tx_data`; sampled while idle |
| `tx_data` | in | Byte to transmit |
| `tx` | out | UART serial output; idle is high |
| `busy` | out | High while a frame is being transmitted |
| `tx_done` | out | One-clock pulse after the stop bit completes |

---

## UART 8N1 Frame

8N1 describes the serial frame format shared by TX and RX. UART has no separate clock wire: both ends must agree on the baud rate, frame format and sampling timing. A frame consists of:

```text
 Idle  Start                  8 data bits, LSB first                   Stop
  1  |   0   |  d0  |  d1  |  d2  |  d3  |  d4  |  d5  |  d6  |  d7  |  1  |
```

The test sends `8'hA5`. The 8 data bits are sent LSB first, so the data-bit sequence is `d0-d7 = 1,0,1,0,0,1,0,1`. Including idle and frame boundaries, the complete wire sequence is `idle=1, start=0, d0-d7=10100101, stop=1`. 

![UART 8N1 transmit frame](images/uart_tx_frame.svg)

---

## Baud Timing

`CLKS_PER_BIT` is the number of FPGA clock cycles used for one UART bit. It is a count, not a time or frequency.

```text
clock frequency = number of FPGA clock cycles / second
clock period    = seconds / FPGA clock cycle
CLKS_PER_BIT    = FPGA clock cycles / UART bit

bit period = CLKS_PER_BIT × clock period
           = (clock cycles / UART bit) × (seconds / clock cycle)
           = seconds / UART bit

bit rate   = clock frequency ÷ CLKS_PER_BIT
           = (clock cycles / second) ÷ (clock cycles / UART bit)
           = UART bits / second
```

For the testbench:

```text
clock frequency = 100 MHz
                = 100,000,000 clock cycles / second
clock period    = 1 / 100 MHz
                = 10 ns / clock cycle
CLKS_PER_BIT    = 4 clock cycles / UART bit

bit period = 4 clock cycles / UART bit × 10 ns / clock cycle
           = 40 ns / UART bit

bit rate   = 100,000,000 clock cycles / second ÷ 4 clock cycles / UART bit
           = 25,000,000 UART bits / second
           = 25 Mbps = 25 Mbit/s

Therefore, 1 UART bit lasts $40\,ns$, and 1 second contains $25,000,000$ UART bit periods.
```

The test rate is deliberately high and is **not** a standard UART baud rate for a physical device.

For hardware, choose the integer closest to:

```text
CLKS_PER_BIT = board clock frequency (clock cycles / second)
             / desired baud rate (UART bits / second)
```

For example, a 50 MHz board clock and 115200 baud would use approximately:

```text
50,000,000 / 115200 ≈ 434 clock cycles / UART bit
```

---

## Simulation

Run from the `04-uart/` directory.

```bash
iverilog -o sim/uart_tx_tb rtl/uart_tx.v tb/uart_tx_tb.v   # compile
vvp sim/uart_tx_tb                                         # run
gtkwave sim/uart_tx.vcd                                    # view waveform
```

Expected output:

```text
VCD info: dumpfile sim/uart_tx.vcd opened for output.
PASS: UART transmitted 8N1 data correctly
```

The testbench checks the idle/reset output, start bit, all eight data bits, stop bit, `busy`, and the one-cycle `tx_done` indication.

---

## Inspect in GTKWave

Inspect these signals (hierarchy: `uart_tx_tb` -> `dut`):

```text
clk
rst_n
tx_start
tx_data
tx
busy
tx_done
dut.state
dut.bit_index
dut.baud_count
```

Check that each frame bit lasts four rising edges of `clk`, that data is sent LSB first, and that `tx` returns high after the stop bit.

---

## UART RX

The receiver waits in its idle state until `rx` goes low, verifies the start bit near its midpoint, samples eight data bits least-significant-bit first, and checks the stop bit.

```text
          +--------------------------+
rx ------>|                          |----> rx_data
clk ----->| UART RX                  |----> rx_valid
rst_n --->| state machine            |----> rx_busy
          |                          |----> rx_done
          |                          |----> frame_error
          +--------------------------+
```

| Signal | Dir | Description |
|--------|-----|-------------|
| `rx` | in | UART serial input; idle is high |
| `rx_data` | out | Received byte |
| `rx_valid` | out | One-clock pulse when the frame is accepted |
| `rx_busy` | out | High while a frame is being received |
| `rx_done` | out | One-clock pulse when stop-bit sampling completes |
| `frame_error` | out | One-clock pulse when the stop bit is low |

## UART TX/RX Loopback

Loopback connects `uart_tx.tx` directly to `uart_rx.rx` inside the FPGA. It verifies that the transmitter and receiver agree on the 8N1 frame and `CLKS_PER_BIT` timing.

```text
                 +------------------+       +------------------+
tx_start ------->|                  |       |                  |----> rx_data
 tx_data ------->|     UART TX      |       |     UART RX      |----> rx_valid
clk/rst_n ------>|                  |--tx-->|                  |----> rx_done
                 +------------------+       |                  |----> frame_error
                                            +------------------+

                             loopback connection
                            tx output to rx input
```

## Simulation for RX and Loopback

Run from the `04-uart/` directory.

```bash
iverilog -o sim/uart_rx_tb rtl/uart_rx.v tb/uart_rx_tb.v
vvp sim/uart_rx_tb
gtkwave sim/uart_rx.vcd

iverilog -o sim/uart_loopback_tb rtl/uart_tx.v rtl/uart_rx.v rtl/uart_loopback.v tb/uart_loopback_tb.v
vvp sim/uart_loopback_tb
gtkwave sim/uart_loopback.vcd
```

Expected output:

```text
PASS: UART received 8N1 data correctly
PASS: UART loopback transmitted and received 8'hA5
```

## How to Design the FSM

An FSM is derived from a state timeline, not invented by listing outputs in advance. For this chapter, the design sources are:

1. **UART wire protocol:** idle high, low start bit, 8 data bits LSB first, high stop bit.
2. **Selected baud timing:** `CLKS_PER_BIT` clock cycles per UART bit.
3. **Module interface:** which signals the testbench or surrounding logic must control or observe.

### TX FSM design

The TX frame timeline defines the states:

```text
IDLE -> START -> DATA[0..7] -> STOP -> IDLE
```

From this timeline, derive the required behavior:

| State | `tx` value | Exit condition | Next state |
|-------|------------|----------------|------------|
| IDLE | 1 | `tx_start == 1` | START |
| START | 0 | bit-period counter reaches `CLKS_PER_BIT - 1` | DATA |
| DATA | `tx_data[bit_index]` | bit counter reaches `CLKS_PER_BIT - 1` | next DATA bit or STOP |
| STOP | 1 | bit-period counter reaches `CLKS_PER_BIT - 1` | IDLE |

The **custom handshake signals** come from the module interface and testbench requirements:

- `busy`: high after TX leaves `IDLE`, low again when `IDLE` returns.
- `tx_done`: one-cycle completion pulse when the STOP bit interval finishes.
- `tx_start`: request input produced by external logic or the testbench.
- `tx_data`: byte provided by external logic or the testbench.

These four names are not guaranteed by the UART protocol; they are implementation choices. Another UART transmitter could use `valid`/`ready`, FIFO signals, or no completion signal at all.

### RX FSM design

The RX frame is also a timeline, but it must detect and sample the incoming serial signal:

```text
IDLE -> START -> DATA[0..7] -> STOP -> IDLE
```

The RX state actions are:

| State | Purpose | Exit condition | Next state |
|-------|---------|----------------|------------|
| IDLE | Keep the receiver ready and wait for `rx == 0` | Falling-edge detection | START |
| START | Wait half a bit period, then verify `rx == 0` | Start midpoint reached | DATA or IDLE |
| DATA | Count one bit period, then sample `rx` | 8 data samples complete | STOP |
| STOP | Wait one bit period and sample `rx` | Stop-bit interval completes | IDLE |

The custom RX outputs come from the module's observable interface:

- `rx_busy`: high while the frame is being received.
- `rx_done`: one-cycle completion pulse after stop-bit sampling.
- `rx_valid`: one-cycle pulse when a byte is accepted.
- `rx_data`: parallel 8-bit result available together with `rx_valid`.
- `frame_error`: pulse when the sampled stop bit is low.

The UART protocol supplies the timing and frame structure. The surrounding-module handshake is defined by the designer. Before writing Verilog, list the states, state actions, exit conditions, next states, and handshake outputs in a table like the one above.

---

## Real UART Design Inputs

A UART module should not be designed only from an 8N1 frame diagram. For a real FPGA or SoC system, collect the following documents before fixing the interface:

| Document | What it defines |
|----------|-----------------|
| UART protocol or serial-interface specification | Frame format, idle level, baud agreement, start/data/stop bits, parity and stop-bit options |
| FPGA/vendor UART IP manual | Existing FIFOs, baud-divider registers, interrupt sources, status/error flags, reset behavior and recommended clocking |
| Board schematic and pin constraints | TX/RX pin names, voltage levels, 3.3 V / 1.8 V compatibility, transceiver or RS232/USB-UART bridge, shared pins |
| FPGA device/clock manual | Available clocks, PLL or MMCM requirements, clock-domain constraints, maximum logic frequency |
| CPU or system interface specification | Bus registers, memory map, DMA/FIFO behavior, AXI/AHB/APB or custom handshake, interrupt routing |
| Software/UART driver documentation | Baud setup, FIFO threshold, interrupt handling, polling API, error recovery and flow control |

When using a vendor UART IP or a SoC UART controller, some of the RTL below may already be implemented by the vendor. The software then configures registers and uses the controller's documented FIFO, status, interrupt and DMA interfaces instead of writing a new frame FSM.

## Handshake Design

Handshake is the control interface between modules or between hardware and software. It is separate from the electrical UART frame. In this chapter, handshake covers four basic steps:

```text
TX handshake:
  1. Request     tx_start = 1
  2. Busy        tx_busy = 1 while the frame is being sent
  3. Data stable tx_data is held unchanged during the request
  4. Completion  tx_done = 1 for one clock; tx_busy returns low

RX handshake:
  1. Receive     rx detects the UART start bit
  2. Busy        rx_busy = 1 while the frame is being received
  3. Data valid  rx_valid = 1 together with rx_data for one clock
  4. Completion  rx_done = 1, or frame_error = 1 if stop is invalid
```

Handshake names can be grouped by purpose:

| Purpose | TX example | RX example | Meaning |
|---------|------------|------------|---------|
| Request | `tx_start` | falling edge on `rx` | A transfer is requested or detected |
| Busy / ready | `tx_busy` / `tx_ready` | `rx_busy` / `rx_ready` | Hardware can or cannot accept more work |
| Data validity | `tx_data` is stable | `rx_valid` with `rx_data` | Data is available and considered valid |
| Completion / error | `tx_done`, `frame_error` | `rx_done`, `frame_error` | Transfer ended successfully or failed |

Handshake is a control interface, while the UART frame is a line-level protocol. It is also possible to use `valid/ready` handshakes instead of `start/busy/done` in a FIFO or bus-style design.

### Common sources of handshake rules

Handshake rules come from several separate layers. Do not mix their responsibilities:

```text
Layer 1: External UART wire protocol
  idle / start / 8 data bits / stop
  baud, parity, stop-bit count
                    |
                    v
Layer 2: UART controller or vendor UART IP
  TX/RX FIFO, baud divider, status/error flags
  interrupt, DMA request, reset and clock requirements
                    |
                    v
Layer 3: CPU/system data-transfer interface
  memory-mapped registers / AXI / AHB / APB
  CPU polling or interrupts
  DMA / RX threshold / FIFO handshake
                    |
                    v
Layer 4: Local FPGA integration design
  valid/ready or start/busy/done signals
  clock-domain crossings, reset sequencing
  connections between CPU, DMA, FIFO and application logic
                    |
                    v
RTL implementation and testbench
  state machine, counters, FIFO logic and interface checks
```

| Layer | Main reference document | Defines |
|-------|-------------------------|---------|
| 1. Wire protocol | UART/serial communication specification | Frame level, LSB order, baud agreement, parity and stop bits |
| 2. Controller/IP | UART IP manual or SoC UART TRM | Controller registers, FIFOs, interrupts, DMA, status and errors |
| 3. System interface | CPU, SoC interconnect and DMA specifications | How software or hardware transfers bytes to/from the controller |
| 4. Local integration | Local interface specification and schematics | Signals and timing between your RTL modules and external components |

## Practice

1. Change the RX testbench input frame and verify `rx_data`.
2. Add a frame with a low stop bit and confirm `frame_error` pulses.
3. Run the loopback testbench and compare `tx_data` with `rx_data`.
4. Change `CLKS_PER_BIT` consistently in TX, RX, and loopback tests.

## Verification Checklist

- [ ] TX sends a valid 8N1 frame
- [ ] RX detects the start bit and samples data bits
- [ ] RX reports `rx_valid` and `rx_done`
- [ ] RX reports a stop-bit frame error
- [ ] TX-to-RX loopback receives the transmitted byte
- [ ] All three simulations report PASS

---

## Next Chapter

### Chapter 05 - 7-Segment Display

Chapter 04 completes UART transmit, receive, and loopback practice. Chapter 05 displays values using a 7-segment display.

