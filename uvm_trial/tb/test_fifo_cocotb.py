# cocotb 2.x sanity test for sync_fifo (Phase 1B backup path)
# Proves the Python-side verification stack works on Verilator.

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge
import random


async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.wr_en.value = 0
    dut.rd_en.value = 0
    for _ in range(3):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


@cocotb.test()
async def fifo_basic(dut):
    """Write 4 values, read them back in order."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)

    assert dut.empty.value == 1, "FIFO should start empty"

    # write 4 values
    for v in (0xA1, 0xB2, 0xC3, 0xD4):
        dut.wr_en.value = 1
        dut.wr_data.value = v
        await RisingEdge(dut.clk)
    dut.wr_en.value = 0

    assert dut.empty.value == 0, "FIFO should not be empty after 4 writes"

    # read back in order
    for exp in (0xA1, 0xB2, 0xC3, 0xD4):
        dut.rd_en.value = 1
        await RisingEdge(dut.clk)
        dut.rd_en.value = 0
        await FallingEdge(dut.clk)
        got = dut.rd_data.value
        assert got == exp, f"read mismatch: got {got:#x} exp {exp:#x}"

    assert dut.empty.value == 1, "FIFO should be empty again"


@cocotb.test()
async def fifo_random(dut):
    """Constrained-random traffic vs Python reference model."""
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await reset_dut(dut)
    random.seed(42)

    from collections import deque
    model = []
    pending = deque()  # expected read data, ordered
    DEPTH = 16
    n_checked = 0

    for _ in range(400):
        wr = random.random() < 0.6
        rd = random.random() < 0.4
        data = random.randint(0, 255)

        do_wr = wr and len(model) < DEPTH
        do_rd = rd and len(model) > 0
        dut.wr_en.value = do_wr
        dut.rd_en.value = do_rd
        dut.wr_data.value = data

        await RisingEdge(dut.clk)
        if do_wr:
            model.append(data)
        if do_rd:
            pending.append(model.pop(0))

        # sample registered outputs at falling edge (safe point)
        await FallingEdge(dut.clk)
        if pending:
            exp = pending.popleft()
            got = dut.rd_data.value
            n_checked += 1
            assert got == exp, f"mismatch #{n_checked}: got {got:#x} exp {exp:#x}"

    assert dut.empty.value == 1 or len(model) > 0, "state lost"
    # drain: read until both FIFO and model are empty, comparing every read
    drain_guard = DEPTH * 2
    while model:
        dut.wr_en.value = 0
        can_rd = dut.empty.value == 0 and len(model) > 0
        dut.rd_en.value = can_rd
        await RisingEdge(dut.clk)
        if can_rd:
            exp = model.pop(0)
            pending.append(exp)
        await FallingEdge(dut.clk)
        if pending:
            exp2 = pending.popleft()
            got = dut.rd_data.value
            n_checked += 1
            assert got == exp2, f"drain mismatch #{n_checked}: got {got:#x} exp {exp2:#x}"
        drain_guard -= 1
        assert drain_guard > 0, "drain hung — FIFO never emptied"

    dut.rd_en.value = 0
    await RisingEdge(dut.clk)
    assert dut.empty.value == 1, f"drained model but FIFO non-empty (count mismatch)"
    dut._log.info(f"checked {n_checked} reads, all OK")
