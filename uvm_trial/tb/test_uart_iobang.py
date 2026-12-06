# cocotb 2.x bit-bang test for uart_top (Phase 2B), LOOPBACK=0.
# Run:  make -f Makefile.uart LOOPBACK=0
# Test 1: testbench drives rxd serially; DUT must assemble the byte.
# Test 2: DUT transmits; testbench samples txd at mid-bit; framing checked.
# Test 3: stop bit forced low -> rx_err (framing error) must pulse.
#
# Pattern note: rx_done/rx_err pulse at mid-stop-bit, i.e. while the
# testbench is still driving the frame, so a concurrent monitor records
# them instead of polling after the fact.

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge
import random

BAUD_DIV = 87  # bit ~= 870 ns at 100 MHz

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
    while True:
        await FallingEdge(dut.clk)
        if dut.rx_done.value == 1 or dut.rx_err.value == 1:
            rx_log.append((int(dut.rx_data.value), int(dut.rx_err.value)))


async def wait_clks(dut, n):
    for _ in range(n):
        await RisingEdge(dut.clk)


@cocotb.test()
async def uart_rx_bitbang(dut):
    """60 random bytes driven bit-by-bit into rxd, LSB first."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)
    cocotb.start_soon(rx_monitor(dut))
    random.seed(777)

    for i in range(60):
        byte = random.randint(0, 255)
        n_before = len(rx_log)

        dut.rxd.value = 0                      # start bit
        await wait_clks(dut, BAUD_DIV)
        for k in range(8):                     # 8 data bits, LSB first
            dut.rxd.value = (byte >> k) & 1
            await wait_clks(dut, BAUD_DIV)
        dut.rxd.value = 1                      # stop bit

        guard = 5 * BAUD_DIV
        while len(rx_log) == n_before and guard > 0:
            await FallingEdge(dut.clk)
            guard -= 1
        assert len(rx_log) > n_before, f"byte #{i}: rx_done never came"
        got, err = rx_log[-1]
        assert err == 0, f"byte #{i}: framing error on good frame"
        assert got == byte, f"byte #{i}: got {got:#02x} exp {byte:#02x}"
    dut._log.info("rx bit-bang: 60/60 random bytes OK")


@cocotb.test()
async def uart_rx_framing_error(dut):
    """Stop bit held low must raise rx_err, not rx_done."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)
    cocotb.start_soon(rx_monitor(dut))

    dut.rxd.value = 0
    await wait_clks(dut, BAUD_DIV)
    for k in range(8):
        dut.rxd.value = (0xC3 >> k) & 1
        await wait_clks(dut, BAUD_DIV)
    dut.rxd.value = 0                          # bad stop bit

    guard = 5 * BAUD_DIV
    while not any(err == 1 for _, err in rx_log) and guard > 0:
        await FallingEdge(dut.clk)
        guard -= 1
    assert any(err == 1 for _, err in rx_log), "rx_err never pulsed"
    assert not any(err == 0 for _, err in rx_log), \
        "rx_done must not pulse on a framing error"
    dut.rxd.value = 1
    dut._log.info("framing error detected as expected")


@cocotb.test()
async def uart_tx_waveform(dut):
    """40 random TX bytes; sample txd at mid-bit, verify full framing."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)

    random.seed(31337)
    for i in range(40):
        byte = random.randint(0, 255)
        dut.start.value = 1
        dut.tx_data.value = byte
        await RisingEdge(dut.clk)   # edge where start is accepted, txd->0
        dut.start.value = 0

        bits = []
        edges = 0
        for k in range(10):
            target = k * BAUD_DIV + BAUD_DIV // 2  # mid-bit k, clks after E0
            while edges < target:
                await RisingEdge(dut.clk)
                edges += 1
            await FallingEdge(dut.clk)  # safe sample point
            bits.append(int(dut.txd.value))

        assert bits[0] == 0, f"byte #{i}: start bit not low"
        exp_data = [(byte >> k) & 1 for k in range(8)]
        assert bits[1:9] == exp_data, \
            f"byte #{i}: data mismatch {bits[1:9]} vs {exp_data}"
        assert bits[9] == 1, f"byte #{i}: stop bit not high"

        guard = 2 * BAUD_DIV
        saw_done = False
        while guard > 0:
            await FallingEdge(dut.clk)
            if dut.tx_done.value == 1:
                saw_done = True
                break
            guard -= 1
        assert saw_done, f"byte #{i}: tx_done never came"
    dut._log.info("tx waveform: 40/40 random bytes, framing OK")