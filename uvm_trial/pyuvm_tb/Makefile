# cocotb 2.x Makefile — pyuvm testbench for sync_fifo on Verilator
# Reuses the plain cocotb_top wrapper from ../tb (DUT + clock/reset only).
TOPLEVEL_LANG = verilog
SIM = verilator

VERILOG_SOURCES = ../dut/sync_fifo.sv ../tb/cocotb_top.sv
TOPLEVEL = cocotb_top
MODULE = pyuvm_fifo_tb
EXTRA_ARGS = --timing -Wno-fatal

include $(shell cocotb-config --makefiles)/Makefile.sim