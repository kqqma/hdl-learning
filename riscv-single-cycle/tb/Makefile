SIM ?= icarus
TOPLEVEL_LANG ?= verilog

# which block to test (override with: make BLOCK=imm_gen)
BLOCK ?= alu
VERILOG_SOURCES = $(PWD)/../rtl/$(BLOCK).sv
TOPLEVEL = $(BLOCK)
MODULE   = test_$(BLOCK)

# SystemVerilog mode for Icarus
COMPILE_ARGS += -g2012

include $(shell cocotb-config --makefiles)/Makefile.sim