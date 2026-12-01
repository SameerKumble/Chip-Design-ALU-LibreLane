# Verilog Academy, stage P6: the serial calculator.
#
#   make test          every testbench: each block, then the whole system
#   make tb_alu        one testbench (any name from tb/, without .v)
#   make system        the system testbench (same as make tb_serial_calc)
#   make wave          run the system testbench and open its waveform in GTKWave
#                      (make wave VIEWER=surfer uses Surfer instead)
#   make synth         synthesize the system with Yosys and print its size
#   make synth-ice40   the same, mapped to a Lattice iCE40 FPGA
#   make clean         delete build/

IVERILOG := iverilog -g2005 -Wall -Wno-timescale
VVP      := vvp -n
VIEWER   ?= gtkwave

# The design files each testbench needs.
SYSTEM_SRC := rtl/serial_calc.v rtl/uart_rx.v rtl/uart_tx.v rtl/fifo.v rtl/alu.v \
              rtl/timer.v rtl/tick_gen.v rtl/rr_arbiter.v rtl/bus_mux.v
tb_addsub_SRC          := rtl/addsub.v
tb_alu_SRC             := rtl/alu.v
tb_tick_gen_SRC        := rtl/tick_gen.v
tb_timer_SRC           := rtl/timer.v
tb_fifo_SRC            := rtl/fifo.v
tb_fifo_scoreboard_SRC := rtl/fifo.v
tb_uart_tx_SRC         := rtl/uart_tx.v
tb_uart_rx_SRC         := rtl/uart_rx.v
tb_rr_arbiter_SRC      := rtl/rr_arbiter.v
tb_bus_mux_SRC         := rtl/bus_mux.v
tb_serial_calc_SRC     := $(SYSTEM_SRC)

TESTS := tb_addsub tb_alu tb_tick_gen tb_timer tb_fifo tb_fifo_scoreboard \
         tb_uart_tx tb_uart_rx tb_rr_arbiter tb_bus_mux tb_serial_calc

.PHONY: test system wave synth synth-ice40 clean $(TESTS)

# A testbench passes when it prints PASSED and no line with ERROR or FAIL.
test:
	@mkdir -p build; failed=""; \
	for t in $(TESTS); do \
	  if $(MAKE) --no-print-directory -s $$t > build/$$t.log 2>&1 \
	     && grep -q PASSED build/$$t.log && ! grep -q -e ERROR -e FAIL build/$$t.log; then \
	    echo "  pass  $$t"; \
	  else \
	    echo "  FAIL  $$t   (see build/$$t.log)"; failed="$$failed $$t"; \
	  fi; \
	done; \
	if [ -n "$$failed" ]; then echo "Not passing yet:$$failed"; exit 1; fi; \
	echo "All testbenches passed."

$(TESTS): %: tb/%.v
	@mkdir -p build
	$(IVERILOG) -o build/$@.vvp tb/$@.v $($@_SRC)
	$(VVP) build/$@.vvp

system: tb_serial_calc

wave: tb_serial_calc
	$(VIEWER) build/tb_serial_calc.vcd

synth:
	@mkdir -p build
	yosys -l build/synth.log -s synth/serial_calc.ys

synth-ice40:
	@mkdir -p build
	yosys -l build/synth_ice40.log -p "read_verilog $(SYSTEM_SRC); synth_ice40 -top serial_calc; stat"

clean:
	rm -rf build
