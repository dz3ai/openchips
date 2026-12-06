# openchips — Open-Source Silicon Workflow, Verified End-to-End

Hands-on verification of the open-source chip design stack on a real machine:
RTL → GDS physical implementation, open-source verification (UVM on Verilator), and
shuttle/market intelligence for fabrication.

Companion to the "Open Source Chips" research notes (2026-11 survey).

## Results

| Track | Result |
|-------|--------|
| **RTL → GDS** | SERV RISC-V core on IHP SG13G2 via LibreLane 3.0.17: 80-step Classic flow in ~5 min. Magic/KLayout DRC **0 errors**, Netgen LVS **0 errors**, setup WS **+10.44 ns** / hold WS **+0.11 ns** @ 20 ns clock, 0 antenna violations. |
| **RTL → GDS, sky130** | SERV on sky130A, clock-iteration loop 30→20→15→18 ns: signoff green (DRC/LVS/XOR/antenna 0) at **18 ns = 55.6 MHz**, overall WNS +0.67 ns (ss_100C-bound; 15 ns fails at -2.45 ns). Die 399×410 µm — half the IHP die. |
| **UVM on Verilator** | Verilator 5.054 + Accellera UVM 2020-3.2: minimal test **PASSED**; full agent (seq→sqr→drv→mon→scoreboard) driving a sync FIFO: **105 constrained-random reads, 0 errors**. cocotb 2.1.0 side-path: 2/2 tests, 154 reads verified. |
| **UART cocotb** | Self-written parameterized UART TX/RX (Phase 2B): **5/5 tests** — 120+60 random bytes loopback/bit-bang, walking patterns, framing-error injection, mid-bit TX waveform capture. 220 randomized bytes total. |
| **Tapeout intel** | Tiny Tapeout open shuttles, pricing (tile €70, min 1-tile+PCB = €385), 2027 schedule incl. IHP return; wafer.space GF180MCU slot pricing ($2k/$4k/$7k per 1,000 dies). SERV die ≈ 9.1 1×1-tile areas — fits a 4x4 TT block size-wise; realistic TT targets are small IP (UART/FIFO-class). |

Layout render (SERV, IHP SG13G2, 559×578 µm):

![SERV layout](serv-librelane/serv-ihp-layout.png)

Layout render (SERV, sky130A, 399×410 µm @ 18 ns converged run):

![SERV sky130 layout](serv-librelane/serv-sky130-layout.png)

## Repo layout

```
├── serv/                  → git submodule: olofk/serv (ISC) — the DUT for 1A
├── serv-librelane/
│   ├── config.yaml        # LibreLane config (pdk::ihp-sg13g2 / pdk::sky130* sections)
│   ├── serv-ihp-layout.png
│   └── runs/
│       ├── serv-ihp-1/
│       │   ├── final/     # signoff views: GDS, SDF, SPEF, netlists, metrics, render
│       │   └── flow.log   # complete 80-step flow log
│       └── serv-sky130-{1,2,3}/   # Phase 2B: clock-iteration runs on sky130A
├── uvm_trial/
│   ├── dut/sync_fifo.sv   # 8-bit × 16-deep sync FIFO (registered read, latency 1)
│   ├── dut/uart_tx.v      # UART TX, parameterized baud divider (Phase 2B)
│   ├── dut/uart_rx.v      # UART RX, 2-FF sync + mid-bit sampling (Phase 2B)
│   ├── tb/fifo_tb.sv      # full UVM env: pipelined negedge-sampled monitor + scoreboard
│   ├── tb/top.sv          # UVM top (config_db + run_test + VCD dump)
│   ├── tb/cocotb_top.sv   # bare top for cocotb
│   ├── tb/test_fifo_cocotb.py  # cocotb 2.x tests (basic + randomized vs Python model)
│   ├── tb/Makefile        # cocotb 2.x on Verilator (FIFO)
│   ├── tb/uart_top.sv     # UART top with LOOPBACK param mux (Phase 2B)
│   ├── tb/test_uart_loopback.py  # 120 random + 20 walker bytes via internal loop
│   ├── tb/test_uart_iobang.py    # bit-bang RX 60 bytes + framing error + TX waveform
│   ├── tb/Makefile.uart   # cocotb 2.x on Verilator (UART, LOOPBACK=0/1)
│   └── fifo_uvm.vcd      # UVM run waveform
└── vendor/uvm/            # UVM 2020-3.2 concatenated sources + Verilator DPI (Apache-2.0)
```

## Reproduce

### RTL → GDS (LibreLane, containerized)

```bash
git clone --recurse-submodules https://github.com/dz3ai/openchips
cd openchips/serv-librelane
librelane --docker-mount "$(pwd)/.." --dockerized \
  -p ihp-sg13g2 -f classic -j 16 --run-tag serv-ihp config.yaml
```

Requirements: `pip install librelane`, a Docker-compatible engine (podman works),
and the PDK at the version pinned by `librelane/pdk_hashes.yaml` — **do not use
the latest PDK release**, its config schema is incompatible with LibreLane 3.0.17.
sky130 (`-p sky130A`, pinned `8afc8346...`) needs no mirror tricks if `~/.ciel`
already holds that version; IHP (`c4b8b4e5...`) needed the local-mirror workaround
(see gotcha 2). The config's `pdk::sky130*` section carries the clock/Utilization
overrides — iterate `CLOCK_PERIOD` downward while setup WS stays ≥ 0.

### UVM on Verilator

```bash
cd uvm_trial
verilator --binary --vpi --timing -j 16 -Wno-fatal \
  +incdir+tb +incdir+../vendor/uvm \
  ../vendor/uvm/uvm_pkg_all_v2020_3_2_dpi.svh \
  ../vendor/uvm/v2020_3_2/dpi/uvm_dpi.cc \
  dut/sync_fifo.sv tb/fifo_tb.sv tb/top.sv \
  --top-module top --trace
./obj_dir/Vtop +UVM_TESTNAME=fifo_test   # → 0 errors
```

Requirements: Verilator ≥ 5.052 (UVM support), **z3** on PATH (constraint solver
for `randomize()` — silently fatal if missing), GCC ≥ 11 (C++20 coroutines).

### cocotb side-path

```bash
cd uvm_trial/tb && make    # SIM=verilator, 2 tests
```

### UART cocotb (Phase 2B)

```bash
cd uvm_trial/tb
make -f Makefile.uart LOOPBACK=1   # internal txd->rxd loop: 2 tests
make -f Makefile.uart LOOPBACK=0   # external bit-bang RX + TX waveform: 3 tests
```

Note: changing `LOOPBACK` changes `COMPILE_ARGS`; the cocotb/Verilator makefiles
do not rebuild on that alone — `rm -rf sim_build` first when switching modes.

## Gotchas worth knowing (all hit for real)

1. **ghcr.io stalls from CN networks** → pull via `ghcr.1ms.run` / `ghcr.nju.edu.cn`, then `podman tag`.
2. **ciel fetch hangs** (httpx chokes on GitHub redirects; curl is fine) → mirror assets locally, rewrite manifest URLs, `--data-source static-web:http://127.0.0.1:8777`.
3. **`curl --max-time` truncates large files** → always `zstd -t` the PDK tarballs.
4. **Verilator `randomize()` needs z3** — no solver, instant `UVM_FATAL`.
5. **Coroutines read post-NBA values after `@(posedge)`** → sample testbench monitors on negedge.
6. **Transactions driven before reset deassertion are silently swallowed** → `wait (rst_n === 1)` in the driver.
7. `before` is a SystemVerilog reserved keyword.
8. cocotb 2.x: `TOPLEVEL_LANG = verilog` (not `verilator`), and `VERILOG_SOURCES` is mandatory.
9. **Back-to-back UART frames lose the start pulse**: `rx_done` fires mid-stop-bit
   while TX is still busy — wait for `tx_busy` to clear before re-arming `start`,
   and record `rx_done`/`rx_err` with a concurrent monitor (they pulse for one
   clk and are mutually exclusive).
10. **cocotb/Verilator `sim_build` ignores `COMPILE_ARGS` changes** — after
    changing `-G` parameters, `rm -rf sim_build` or you silently run the old build.
11. Verilator 5 top-level parameter override is `-GNAME=value`; the old `-P`
    flag is gone (`%Error: Invalid option`).
12. Tightening SDC can *shrink* the critical path (timing-driven optimization
    gets more aggressive) — don't assume period→slack is linear across runs.
13. **Judge signoff by overall `timing__setup__ws`, not the nom/typical corner** —
    on sky130A the ss_100C_1v60 corner bound every run and went negative (-2.45 ns)
    at 15 ns while nom_tt still showed +6.17 ns. The flow's corner summary
    ("Setup violations found in the following corners: …") is the line to read.

## Licenses

- `serv/` — ISC (upstream olofk/serv, git submodule)
- `vendor/uvm/` — Apache-2.0 (Accellera UVM 2020-3.2 + Verilator test_regress DPI, vendored for reproducibility)
- Everything else — see commit history; design sources and scripts in this repo are provided as-is for reference.
