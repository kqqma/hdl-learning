SIM ?= icarus
TOPLEVEL_LANG ?= verilog

# which block to test (override with: make BLOCK=imm_gen)
BLOCK ?= alu
VERILOG_SOURCES = $(PWD)/../rtl/$(BLOCK).sv
ifeq ($(BLOCK),cpu)
VERILOG_SOURCES = $(wildcard $(PWD)/../rtl/*.sv)
endif
ifeq ($(BLOCK),soc)
VERILOG_SOURCES = $(wildcard $(PWD)/../rtl/*.sv) $(PWD)/../../uart/rtl/uart_tx.sv $(PWD)/../../uart/rtl/baud_gen.sv
endif
TOPLEVEL = $(BLOCK)
COCOTB_TEST_MODULES = test_$(BLOCK)

# one build folder per block, so switching BLOCK always uses the right design
SIM_BUILD = sim_build/$(BLOCK)

# SystemVerilog mode for Icarus
COMPILE_ARGS += -g2012

include $(shell cocotb-config --makefiles)/Makefile.sim