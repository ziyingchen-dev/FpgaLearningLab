# Chapter 03 - PLL

## Overview

A PLL, or Phase-Locked Loop, is a clock-generation block inside an FPGA. The board supplies an input clock; the PLL can generate a different clock for the design.

This chapter starts with a small **simulation-only PLL model**. It is not a real PLL and must be replaced with vendor PLL IP before programming an FPGA.

Topics: clock input, generated clock, frequency division, `locked` signal, testbench, waveform verification.

---

## Directory Structure

```text
03-pll/
├─ rtl/
│  ├─ pll_sim_model.v
│  └─ pll_led.v
├─ tb/
│  └─ pll_led_tb.v
├─ sim/
│  ├─ pll_led_tb             (generated executable)
│  └─ pll_led.vcd            (generated waveform)
├─ images/
│  └─ pll_led_waveform.svg
└─ README.md
```

---

## Design

The demo connects the input clock to a PLL model, then uses the generated clock to run a small LED counter.

```text
Board clock
   clk_in
     |
     v
+----------------+
| PLL sim model  |
+----+-------+---+
     +--> clk_out --> LED counter --> led
     +--> locked ----> allow LED counter to run
```

`locked` tells the rest of the design that the PLL is ready. This practice model asserts it after three rising edges of `clk_in`. Once locked, `clk_out` toggles on every rising edge of `clk_in`, producing half the input frequency. The LED counter stays cleared until `locked = 1`.

### Signal Table

| Signal | Dir | Description |
|--------|-----|-------------|
| `clk_in` | in | Input clock for the PLL model |
| `rst_n` | in | Active-low reset |
| `clk_out` | out | Simulated PLL output clock |
| `locked` | out | High when the model is ready |
| `led` | out | LED driven by a counter using `clk_out` |

---

## Behavior

The testbench uses a 100 MHz input clock (10 ns period). This model divides it to a 50 MHz output clock (20 ns period). A real board may use another input frequency and PLL configuration.

```text
rst_n   low resets the model and LED counter
locked  becomes 1 after three input rising edges
clk_out starts toggling after lock; rising edges are 20 ns apart
led     changes only after locked = 1
```

A PLL normally comes from FPGA-vendor IP rather than hand-written portable Verilog. The model here only demonstrates the signals, lock sequencing, and using a generated clock.

---

## Simulation

Run from the `03-pll/` directory.

```bash
iverilog -o sim/pll_led_tb rtl/pll_sim_model.v rtl/pll_led.v tb/pll_led_tb.v  # compile
vvp sim/pll_led_tb                                                            # run
gtkwave sim/pll_led.vcd                                                       # view waveform
```

Expected output:

```text
VCD info: dumpfile sim/pll_led.vcd opened for output.
PASS: PLL clock and locked behavior are correct
```

The testbench checks reset behavior, that `locked` eventually becomes high, that `clk_out` has a 20 ns period, and that the LED counter starts after lock.

---

## Waveform Snapshot

![PLL clock-path simulation waveform](images/pll_led_waveform.png)

- `rst_n` is released at 12 ns
- The simulation model raises `locked` after three input-clock rising edges
- `clk_out` runs at half the `clk_in` frequency
- `led` changes after the second `clk_out` rising edge

This is a simulation illustration of the divide-by-two model, not a waveform of a real FPGA PLL.

---

## Inspect in GTKWave

In GTKWave, inspect these signals (hierarchy: `pll_led_tb` -> `dut`):

```text
clk_in
clk_out
locked
rst_n
led
dut.counter
```

Compare the input and output clock periods. Confirm that the counter and LED remain inactive until `locked` is high.

---

## Next Chapter

### Chapter 04 - UART

Chapter 03 introduces clock generation. Chapter 04 uses a clocked design to send and receive serial data.
