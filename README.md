# openchips — Open-Source Silicon Stack, Verified End-to-End

[English](README.md) | [简体中文](README.zh-CN.md)

Hands-on verification of the open-source chip design stack on a real machine:
RTL → GDS physical implementation, open-source verification (UVM on Verilator), and
shuttle/market intelligence for fabrication.

Companion to the "Open Source Chips" research notes (2026-11 survey).

## Results

| Track | Result |
|-------|--------|
| **RTL → GDS** | SERV RISC-V core on IHP SG13G2 via LibreLane 3.0.17: 80-step Classic flow in ~5 min. Magic/KLayout DRC **0 errors**, Netgen LVS **0 errors**, setup WS **+10.44 ns** / hold WS **+0.11 ns** @ 20 ns clock, 0 antenna violations. |
| **UVM on Verilator** | Verilator 5.054 + Accellera UVM 2020-3.2: minimal test **PASSED**; full agent (seq→sqr→drv→mon→scoreboard) driving a sync FIFO: **105 constrained-random reads, 0 errors**. cocotb 2.1.0 side-path: 2/2 tests, 154 reads verified. |
| **Tapeout intel** | Tiny Tapeout open shuttles, pricing (tile €70, min 1-tile+PCB = €385), 2027 schedule incl. IHP return; wafer.space GF180MCU slot pricing ($2k/$4k/$7k per 1,000 dies). |

Layout render (SERV, IHP SG13G2, 559×578 µm):

![SERV layout](serv-librelane/serv-ihp-layout.png)

## Repo layout

```
├── serv/                  → git submodule: olofk/serv (ISC) — the DUT for 1A
├── serv-librelane/
│   ├── config.yaml        # LibreLane config (pdk::ihp-sg13g2 / pdk::sky130* sections)
│   ├── serv-ihp-layout.png
│   └── runs/serv-ihp-1/
│       ├── final/         # signoff views: GDS, SDF, SPEF, netlists, metrics, render
│       └── flow.log       # complete 80-step flow log
├── uvm_trial/
│   ├── dut/sync_fifo.sv   # 8-bit × 16-deep sync FIFO (registered read, latency 1)
│   ├── tb/fifo_tb.sv      # full UVM env: pipelined negedge-sampled monitor + scoreboard
│   ├── tb/top.sv          # UVM top (config_db + run_test + VCD dump)
│   ├── tb/cocotb_top.sv   # bare top for cocotb
│   ├── tb/test_fifo_cocotb.py  # cocotb 2.x tests (basic + randomized vs Python model)
│   ├── tb/Makefile        # cocotb 2.x on Verilator
│   ├── formal/            # SymbiYosys formal properties for sync_fifo (Phase 2C, in progress)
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
and the IHP SG13G2 PDK at the version pinned by `librelane/pdk_hashes.yaml`
(`c4b8b4e5...`) fetched via `ciel` — **do not use the latest PDK release**, its
config schema is incompatible with LibreLane 3.0.17.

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

## Gotchas worth knowing (all hit for real)

1. **ghcr.io stalls from CN networks** → pull via `ghcr.1ms.run` / `ghcr.nju.edu.cn`, then `podman tag`.
2. **ciel fetch hangs** (httpx chokes on GitHub redirects; curl is fine) → mirror assets locally, rewrite manifest URLs, `--data-source static-web:http://127.0.0.1:8777`.
3. **`curl --max-time` truncates large files** → always `zstd -t` the PDK tarballs.
4. **Verilator `randomize()` needs z3** — no solver, instant `UVM_FATAL`.
5. **Coroutines read post-NBA values after `@(posedge)`** → sample testbench monitors on negedge.
6. **Transactions driven before reset deassertion are silently swallowed** → `wait (rst_n === 1)` in the driver.
7. `before` is a SystemVerilog reserved keyword.
8. cocotb 2.x: `TOPLEVEL_LANG = verilog` (not `verilator`), and `VERILOG_SOURCES` is mandatory.

## Licenses

- `serv/` — ISC (upstream olofk/serv, git submodule)
- `vendor/uvm/` — Apache-2.0 (Accellera UVM 2020-3.2 + Verilator test_regress DPI, vendored for reproducibility)
- Everything else — see commit history; design sources and scripts in this repo are provided as-is for reference.

See [CHANGELOG.md](CHANGELOG.md) ([中文](CHANGELOG.zh-CN.md)) for the full timeline.
