# cocotb 2.x Makefile for sync_fifo on Verilator
TOPLEVEL_LANG = verilog
SIM = verilator

VERILOG_SOURCES = ../dut/sync_fifo.sv cocotb_top.sv
TOPLEVEL = cocotb_top
MODULE = test_fifo_cocotb
EXTRA_ARGS = --timing -Wno-fatal

include $(shell cocotb-config --makefiles)/Makefile.sim
