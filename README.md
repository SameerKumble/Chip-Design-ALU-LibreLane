# Serial calculator: your Verilog Academy kit

This folder holds the blocks you wrote in the Project Spine and everything you
need for the last stage, P6: stitching them into a serial calculator and
running it with real tools. Icarus Verilog simulates, GTKWave shows the
waveforms and Yosys synthesizes. The tutorial for this stage:
https://teaching.dcn.itec.kit.edu/verilog-academy/en/hardware/projects/06-serial-system

Downloaded on 2026-11-28.

## Your blocks

| File | Exercise | State |
|---|---|---|
| `rtl/addsub.v` | Fix-It P1 · Adder/Subtractor Flags | solved |
| `rtl/alu.v` | Exercise P1 · ALU with Status Flags | solved |
| `rtl/tick_gen.v` | Fix-It P2 · Tick Generator | solved |
| `rtl/timer.v` | Exercise P2 · Countdown Timer with Prescaler | solved |
| `rtl/fifo.v` | Exercise P3 · Synchronous FIFO | solved |
| `tb/tb_fifo_scoreboard.v` | Fix-It P3 · FIFO Testbench That Misses Bugs | solved |
| `rtl/uart_tx.v` | Exercise P4 · UART Transmitter | solved |
| `rtl/uart_rx.v` | Fix-It P4 · UART Receiver | solved |
| `rtl/rr_arbiter.v` | Exercise P5 · Round-Robin Arbiter | solved |
| `rtl/bus_mux.v` | Fix-It P5 · Bus Multiplexer | solved |

A block that is not solved yet will fail its testbench below. Finish it in the
course, or fix it here in your editor: the file is yours now.

## What is where

| Path | Contents |
|---|---|
| `rtl/` | The design: your nine blocks and `serial_calc.v`, the top level you build in stage P6 (it starts as a skeleton) |
| `tb/` | One testbench per block (the ones from the course) and `tb_serial_calc.v`, which tests the whole system |
| `synth/serial_calc.ys` | The Yosys script: synthesis, a check for latches and two drivers, and the size |
| `Makefile` | The commands below |
| `build/` | Everything the tools produce; created on the first run, safe to delete |

## Commands

```
make test          every testbench: each block, then the whole system
make tb_alu        one testbench (any name from tb/, without .v)
make system        the system testbench
make wave          the system testbench, then its waveform in GTKWave
                   (make wave VIEWER=surfer opens it in Surfer)
make synth         synthesis with Yosys: checks and size
make synth-ice40   the same, mapped to a Lattice iCE40 FPGA
make clean         delete build/
```

## Without make

Every `make` target is one or two commands you can type yourself, for example
on Windows. Run them in this folder:

```
mkdir build
iverilog -g2005 -Wall -Wno-timescale -o build/tb_alu.vvp tb/tb_alu.v rtl/alu.v
vvp -n build/tb_alu.vvp

iverilog -g2005 -Wall -Wno-timescale -o build/tb_serial_calc.vvp tb/tb_serial_calc.v rtl/serial_calc.v rtl/uart_rx.v rtl/uart_tx.v rtl/fifo.v rtl/alu.v rtl/timer.v rtl/tick_gen.v rtl/rr_arbiter.v rtl/bus_mux.v
vvp -n build/tb_serial_calc.vvp
gtkwave build/tb_serial_calc.vcd

yosys -s synth/serial_calc.ys
```

`-g2005` selects Verilog-2005 (the course uses `$clog2` from it), `-Wall`
shows all warnings, and `-Wno-timescale` hides one about `` `timescale ``
that does not matter here.
