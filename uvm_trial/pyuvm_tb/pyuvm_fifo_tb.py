# Phase 2C — pyuvm 5.0 UVM-style testbench for sync_fifo
# DUT: ../dut/sync_fifo.sv (WIDTH=8, DEPTH=16), wrapper: ../tb/cocotb_top.sv
#
# UVM component model in pure Python (impl-plan 2C task 3):
#   test -> env -> agent(sequencer/driver/monitor) + scoreboard
#   driver: pull-mode (seq_item_port.get_next_item / item_done)
#   monitor: samples at RisingEdge — inputs are the item being committed at
#            that edge (driver holds them until FallingEdge), outputs are the
#            post-commit state (registered rd_data, combinational full/empty)
#   scoreboard: uvm_subscriber, reference model (deque + count), checks
#            committed-read data and post-edge flags every cycle
#
# Test plan (mirrors the formal property set, in simulation):
#   1. rand  — 300 constrained-random rw items (simultaneous-rw coverage)
#   2. fill  — 40 back-to-back writes: FIFO saturates at DEPTH, excess
#              writes must be blocked (full flag held)
#   3. drain — 40 back-to-back reads: data returns in order, empty reached
#
# Run: make -C uvm_trial/pyuvm_tb   (Verilator + cocotb 2.x)

import random
from collections import deque

import cocotb
from cocotb.triggers import RisingEdge, FallingEdge

from pyuvm import (
    uvm_root,
    uvm_test,
    uvm_env,
    uvm_agent,
    uvm_driver,
    uvm_monitor,
    uvm_subscriber,
    uvm_sequencer,
    uvm_sequence,
    uvm_sequence_item,
    uvm_analysis_port,
    uvm_config_db,
)

WIDTH = 8
DEPTH = 16

# DUT handle stashed by the cocotb top before run_test(). It must NOT go
# through uvm_config_db at that point: uvm_root.run_test() clears all
# singletons (ConfigDB included) before building the test tree, so the
# config_db set happens in fifo_test.build_phase instead.
_DUT = None


# --------------------------------------------------------------------------
# sequence item / analysis transaction
# --------------------------------------------------------------------------
class fifo_item(uvm_sequence_item):
    """One cycle of stimulus: write/read enables + write data."""

    def __init__(self, name="fifo_item"):
        super().__init__(name)
        self.wr_en = 0
        self.rd_en = 0
        self.wr_data = 0

    def __str__(self):
        return (
            f"wr_en={self.wr_en} rd_en={self.rd_en} "
            f"wr_data=0x{self.wr_data:0{WIDTH // 4}x}"
        )


class fifo_tx:
    """Monitor transaction: inputs committed at this edge + post-edge state."""

    __slots__ = ("wr_en", "rd_en", "wr_data", "full", "empty", "rd_data")

    def __init__(self, **kw):
        for k, v in kw.items():
            setattr(self, k, v)

    def __str__(self):
        return (
            f"tx(wr={self.wr_en},rd={self.rd_en},din=0x{self.wr_data:02x} | "
            f"full={self.full},empty={self.empty},dout=0x{self.rd_data:02x})"
        )


# --------------------------------------------------------------------------
# driver — pull mode, one item per clock cycle
# --------------------------------------------------------------------------
class fifo_driver(uvm_driver):
    def __init__(self, name, parent):
        super().__init__(name, parent)
        self.cycles_driven = 0

    async def run_phase(self):
        dut = self.cdb_get("dut")
        # wait out reset (cocotb_top holds rst_n low for 23 ns)
        while int(dut.rst_n.value) == 0:
            await RisingEdge(dut.clk)
        self.logger.info("driver: reset released, starting traffic")
        while True:
            item = await self.seq_item_port.get_next_item()
            dut.wr_en.value = item.wr_en
            dut.rd_en.value = item.rd_en
            dut.wr_data.value = item.wr_data
            await RisingEdge(dut.clk)  # edge commits this item
            await FallingEdge(dut.clk)  # hold inputs through the edge for
            # the monitor's RisingEdge sample, then idle the second half
            dut.wr_en.value = 0
            dut.rd_en.value = 0
            self.cycles_driven += 1
            self.seq_item_port.item_done()


# --------------------------------------------------------------------------
# monitor — one transaction per clock cycle
# --------------------------------------------------------------------------
class fifo_monitor(uvm_monitor):
    def __init__(self, name, parent):
        super().__init__(name, parent)
        self.ap = uvm_analysis_port("ap", self)

    async def run_phase(self):
        dut = self.cdb_get("dut")
        while int(dut.rst_n.value) == 0:
            await RisingEdge(dut.clk)
        self.logger.info("monitor: sampling")
        while True:
            await RisingEdge(dut.clk)
            self.ap.write(
                fifo_tx(
                    wr_en=int(dut.wr_en.value),
                    rd_en=int(dut.rd_en.value),
                    wr_data=int(dut.wr_data.value),
                    full=int(dut.full.value),
                    empty=int(dut.empty.value),
                    rd_data=int(dut.rd_data.value),
                )
            )


# --------------------------------------------------------------------------
# scoreboard — reference model + per-cycle checking
# --------------------------------------------------------------------------
class fifo_scoreboard(uvm_subscriber):
    def __init__(self, name, parent):
        super().__init__(name, parent)
        self.expected_q = deque()
        self.expected_count = 0
        self.errors = 0
        self.writes_committed = 0
        self.reads_committed = 0
        self.writes_blocked_full = 0
        self.reads_blocked_empty = 0

    def _err(self, msg):
        self.errors += 1
        self.logger.error(f"SB: {msg} (model count={self.expected_count})")

    def write(self, tx):
        # DUT commit decisions use PRE-edge count/full/empty
        cnt_pre = self.expected_count
        wr_commits = bool(tx.wr_en) and cnt_pre < DEPTH
        rd_commits = bool(tx.rd_en) and cnt_pre > 0

        if tx.wr_en and not wr_commits:
            self.writes_blocked_full += 1
        if tx.rd_en and not rd_commits:
            self.reads_blocked_empty += 1

        popped = None
        if rd_commits:
            popped = self.expected_q.popleft()
        if wr_commits:
            self.expected_q.append(tx.wr_data)
        self.expected_count = cnt_pre - int(rd_commits) + int(wr_commits)

        # registered rd_data reflects the read committed at this edge
        if rd_commits:
            self.reads_committed += 1
            if tx.rd_data != popped:
                self._err(
                    f"read data mismatch: got 0x{tx.rd_data:02x}, "
                    f"expected 0x{popped:02x}"
                )
        if wr_commits:
            self.writes_committed += 1

        # post-edge flags must match the model
        if tx.empty != (self.expected_count == 0):
            self._err(f"empty flag mismatch: dut={tx.empty}")
        if tx.full != (self.expected_count == DEPTH):
            self._err(f"full flag mismatch: dut={tx.full}")

    def check_phase(self):
        self.logger.info(
            f"SB summary: writes={self.writes_committed} "
            f"(blocked-by-full {self.writes_blocked_full}), "
            f"reads={self.reads_committed} "
            f"(blocked-by-empty {self.reads_blocked_empty}), "
            f"errors={self.errors}"
        )
        if self.errors:
            raise RuntimeError(f"scoreboard: {self.errors} errors")
        if self.reads_committed == 0:
            raise RuntimeError("scoreboard: no reads were ever committed")


# --------------------------------------------------------------------------
# agent / env / test
# --------------------------------------------------------------------------
class fifo_agent(uvm_agent):
    def build_phase(self):
        self.sequencer = uvm_sequencer("sequencer", self)
        self.driver = fifo_driver("driver", self)
        self.monitor = fifo_monitor("monitor", self)

    def connect_phase(self):
        self.driver.seq_item_port.connect(self.sequencer.seq_item_export)


class fifo_env(uvm_env):
    def build_phase(self):
        self.agent = fifo_agent("agent", self)
        self.scoreboard = fifo_scoreboard("scoreboard", self)

    def connect_phase(self):
        self.agent.monitor.ap.connect(self.scoreboard.analysis_export)


# --------------------------------------------------------------------------
# sequences
# --------------------------------------------------------------------------
class fifo_rand_seq(uvm_sequence):
    def __init__(self, n=300, seed=2026):
        super().__init__("fifo_rand_seq")
        self.n = n
        self.rng = random.Random(seed)

    async def body(self):
        for _ in range(self.n):
            item = fifo_item()
            item.wr_en = 1 if self.rng.random() < 0.60 else 0
            item.rd_en = 1 if self.rng.random() < 0.45 else 0
            item.wr_data = self.rng.randrange(1 << WIDTH)
            await self.start_item(item)
            await self.finish_item(item)


class fifo_fill_seq(uvm_sequence):
    """40 writes with no reads: saturate at DEPTH, excess blocked."""

    def __init__(self, n=40):
        super().__init__("fifo_fill_seq")
        self.n = n

    async def body(self):
        for i in range(self.n):
            item = fifo_item()
            item.wr_en = 1
            item.rd_en = 0
            item.wr_data = (0xA5 * (i + 1)) & 0xFF  # pattern, easy to debug
            await self.start_item(item)
            await self.finish_item(item)


class fifo_drain_seq(uvm_sequence):
    """40 reads with no writes: drain everything, check order + empty."""

    def __init__(self, n=40):
        super().__init__("fifo_drain_seq")
        self.n = n

    async def body(self):
        for _ in range(self.n):
            item = fifo_item()
            item.wr_en = 0
            item.rd_en = 1
            item.wr_data = 0
            await self.start_item(item)
            await self.finish_item(item)


class fifo_test(uvm_test):
    def build_phase(self):
        # run_test() clears singletons (ConfigDB included) before building
        # the tree, so the DUT handle is injected here, not in the cocotb top
        uvm_config_db.set(None, "*", "dut", _DUT)
        self.env = fifo_env("env", self)

    async def run_phase(self):
        self.raise_objection()
        seqr = self.env.agent.sequencer
        self.logger.info("phase 1: random traffic")
        await fifo_rand_seq().start(seqr)
        self.logger.info("phase 2: fill to full")
        await fifo_fill_seq().start(seqr)
        self.logger.info("phase 3: drain")
        await fifo_drain_seq().start(seqr)
        self.logger.info("all sequences complete")
        self.drop_objection()


# --------------------------------------------------------------------------
# cocotb top
# --------------------------------------------------------------------------
@cocotb.test()
async def pyuvm_fifo_test(dut):
    global _DUT
    _DUT = dut  # injected into ConfigDB by fifo_test.build_phase (see above)
    await uvm_root().run_test(fifo_test)