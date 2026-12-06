# cocotb 2.x loopback test for uart_top (Phase 2B).
# Run:  make -f Makefile.uart LOOPBACK=1
# TX bytes circulate txd->rxd internally; every byte must reappear on rx_data.
#
# Pattern note: rx_done pulses at mid-stop-bit while TX is still busy, so
# a concurrent monitor task records every rx_done and the sender only
# re-arms `start` once tx_busy has cleared.

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge
import random

BAUD_DIV = 87  # 100 MHz clk / 87 ~= 1.149 kBd, bit ~= 870 ns

rx_log = []  # list of (data, err) recorded by the monitor


async def reset_dut(dut):
    rx_log.clear()
    dut.rst_n.value = 0
    dut.start.value = 0
    dut.tx_data.value = 0
    dut.rxd.value = 1
    dut.baud_div.value = BAUD_DIV
    for _ in range(3):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def rx_monitor(dut):
    """Record every rx_done pulse (sampled safely on falling edges)."""
    while True:
        await FallingEdge(dut.clk)
        if dut.rx_done.value == 1:
            rx_log.append((int(dut.rx_data.value), int(dut.rx_err.value)))


async def send_byte(dut, byte):
    """Send one byte through loopback, return the byte RX assembled."""
    # wait until TX is idle (rx_done fires mid-stop, TX still busy then)
    guard = 20 * BAUD_DIV
    while guard > 0:
        await FallingEdge(dut.clk)
        if dut.tx_busy.value == 0:
            break
        guard -= 1
    assert guard > 0, "TX never became idle"

    n_before = len(rx_log)
    dut.start.value = 1
    dut.tx_data.value = byte
    await RisingEdge(dut.clk)
    dut.start.value = 0

    guard = 20 * BAUD_DIV
    while len(rx_log) == n_before and guard > 0:
        await FallingEdge(dut.clk)
        guard -= 1
    assert len(rx_log) > n_before, f"rx_done never came for byte {byte:#02x}"
    got, err = rx_log[-1]
    assert err == 0, "unexpected framing error"
    return got


@cocotb.test()
async def uart_loopback_random(dut):
    """120 constrained-random bytes through TX->RX loopback."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)
    cocotb.start_soon(rx_monitor(dut))
    random.seed(2026)

    for i in range(120):
        byte = random.randint(0, 255)
        got = await send_byte(dut, byte)
        assert got == byte, f"byte #{i}: got {got:#02x} exp {byte:#02x}"
    dut._log.info("loopback: 120/120 random bytes OK")


@cocotb.test()
async def uart_loopback_walkers(dut):
    """Walking-ones/zeros + boundary bytes (0x00, 0xFF, 0xA5, 0x5A)."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)
    cocotb.start_soon(rx_monitor(dut))

    patterns = [0x00, 0xFF, 0xA5, 0x5A]
    patterns += [1 << k for k in range(8)]
    patterns += [(~(1 << k)) & 0xFF for k in range(8)]
    for pat in patterns:
        got = await send_byte(dut, pat)
        assert got == pat, f"pattern {pat:#02x}: got {got:#02x}"
    dut._log.info(f"loopback: {len(patterns)} walker/boundary bytes OK")