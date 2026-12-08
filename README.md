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
| **Formal (SymbiYosys)** | Yosys 0.71 + sby 0.71 + z3: **9 properties proved** by k-induction on sync_fifo (no overflow/underflow, full/empty mutex, rw-at-empty, rd_data-hold + covers). Mutant testing: 2 injected bugs each killed by a distinct property → suite is non-vacuous. |
| **Coverage (cocotb 2.x)** | `COCOTB_USER_COVERAGE=1` on Verilator: sync_fifo **98%**, UART loopback **99%**, UART io-bang **99%** → **TOTAL 99%** (100% statements; 4 partial branches are defensive guards that never fire). |
| **pyuvm 5.0** | Full UVM component model in pure Python (test→env→agent+scoreboard, pull-mode driver, per-cycle monitor): 3 sequences (random / fill-to-full / drain), **132 writes + 132 reads checked against reference model, 0 errors**. |
| **riscv-formal on SERV** | riscv-formal @ 07f1eed adapted to upstream `serv_rf_top` (W=4, `RISCV_FORMAL` RVFI): **43/43 checks PASS** (RVFI register consistency + 38 RV32I instruction checks + causal/unique/pc/liveness), full suite ~10 min with bitwuzla (z3 impractical). Mutant-validated: ALU off-by-one injected → `insn_add` check fails with counterexample. |
| **Tapeout intel** | Tiny Tapeout open shuttles, pricing (tile €70, min 1-tile+PCB = €385), 2027 schedule incl. IHP return; wafer.space GF180MCU slot pricing ($2k/$4k/$7k per 1,000 dies). |
| **Signoff gap (2E)** | Measured 4 signoff gaps on sky130 (SERV run 4 + probes). **Parasitic extraction ✅** OpenRCX: 7325 nets, 100% wire coverage, 56k+ coupling caps, 3 corners, ~0.9 s/corner (accuracy vs StarRC unevaluable locally). **CDC ❌** planted-defect design: verilator/yosys detect 0/3; cdc_snitch (best open tool) 0/3 + false-positives correct gray code. **UPF ❌** `read_upf` parses, but `write_upf` segfaults on any power switch; `assign_power_net` → ODB-0329; IEEE 1801 supply infra missing (#5617). **Dynamic IR/EM ❌** OpenROAD static-only (VPWR 0.04%); dynamic needs commercial Voltus/RedHawk. |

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
│   ├── formal/            # SymbiYosys formal properties for sync_fifo
│   │   ├── sync_fifo.sby      # prove project (smtbmc z3, k-induction)
│   │   ├── sync_fifo_props.sv # 9 properties, yosys-0.71-compatible SVA subset
│   │   └── mutant/{A,B}/      # mutant harness (write-guard / read-guard bugs)
│   ├── pyuvm_tb/          # pyuvm 5.0 UVM-style testbench (pure Python)
│   └── fifo_uvm.vcd      # UVM run waveform
├── riscv_formal/          # riscv-formal adaptation for upstream SERV (cfg/wrapper/batch runner)
├── signoff_audit/         # 2E signoff-gap probes: cdc/ (planted-defect design + report), upf/ (OpenROAD UPF round-trip + segfault repro), rcx/ + irdrop_em/ (pointers into run 4)
├── vendor/uvm/            # UVM 2020-3.2 concatenated sources + Verilator DPI (Apache-2.0)
└── vendor/cdc_snitch/     # vendored BerkeleyLab/Bedrock cdc_snitch (BSD-3) for the 2E CDC probe
```

`vendor/riscv-formal/` is a tool clone (pinned @ `07f1eed`, git-ignored); the
local adaptation is tracked in `riscv_formal/` (see its README).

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

### Formal verification (SymbiYosys)

```bash
cd uvm_trial/formal
sby -f sync_fifo.sby       # → 9/9 properties PASS (k-induction: basecase + induction)
# mutant validation (optional, ~1 min each):
cd mutant/A && sby -f mutant.sby   # write-guard removed → killed by a_full_recovers
cd ../B      && sby -f mutant.sby   # read-guard removed  → killed by a_no_underflow
```

Requires yosys ≥ 0.71 and an SMT solver (`z3` here; the engine line is
`smtbmc z3` — first positional arg of yosys-smtbmc). The property file sticks
to the SVA subset yosys 0.71 actually supports (see gotchas).

### Coverage (cocotb 2.x)

```bash
cd uvm_trial/tb
COCOTB_USER_COVERAGE=1 make          # per-test .coverage DBs
python3 -m coverage combine && python3 -m coverage report -m
```

cocotb 2.x renamed the knob: `COCOTB_USER_COVERAGE` (the old `COVERAGE=1`
is gone). Python-side coverage only works on Verilator, not Icarus.

### pyuvm testbench

```bash
cd uvm_trial/pyuvm_tb && make    # Verilator + cocotb 2.x + pyuvm 5.0
```

pip note: on PEP 668 "externally managed" pythons (e.g. Homebrew) use
`python3 -m pip install --break-system-packages pyuvm coverage`.

### riscv-formal on SERV

```bash
cd vendor/riscv-formal && git clone https://github.com/olofk/riscv-formal.git   # @ 07f1eed
cd cores/serv
ln -sfn ../../../../serv serv-src                    # upstream serv submodule as "serv-src"
cp ../../../riscv_formal/{serv_local.cfg,wrapper_serv.sv} .
python3 ../../checks/genchecks.py serv_local          # 43 checks, solver bitwuzla
cp ../../../riscv_formal/run_batch.sh serv_local/ && cd serv_local
./run_batch.sh                                       # all 43 checks, -P2, ~2 h
# or single check: sby -f reg_ch0.sby                # RVFI register consistency → PASS in 5 min
```

The upstream `cores/serv` config targets the `qerv_*` (servile) RTL, which is
now merged into olofk/serv as parameterized `serv_*` modules — the tracked
`riscv_formal/wrapper_serv.sv` + `serv_local.cfg` retarget it at upstream
`serv_rf_top` (W=4). `RISCV_FORMAL` is injected by the generated `defines.sv`.
**Use bitwuzla, not z3** (see gotchas). Details: [`riscv_formal/README.md`](riscv_formal/README.md).

## Gotchas worth knowing (all hit for real)

1. **ghcr.io stalls from CN networks** → pull via `ghcr.1ms.run` / `ghcr.nju.edu.cn`, then `podman tag`.
2. **ciel fetch hangs** (httpx chokes on GitHub redirects; curl is fine) → mirror assets locally, rewrite manifest URLs, `--data-source static-web:http://127.0.0.1:8777`.
3. **`curl --max-time` truncates large files** → always `zstd -t` the PDK tarballs.
4. **Verilator `randomize()` needs z3** — no solver, instant `UVM_FATAL`.
5. **Coroutines read post-NBA values after `@(posedge)`** → sample testbench monitors on negedge.
6. **Transactions driven before reset deassertion are silently swallowed** → `wait (rst_n === 1)` in the driver.
7. `before` is a SystemVerilog reserved keyword.
8. cocotb 2.x: `TOPLEVEL_LANG = verilog` (not `verilator`), and `VERILOG_SOURCES` is mandatory.
9. **yosys 0.71 supports only a slice of SVA**: `assert/assume/cover property (<boolean>)`
   with `@(posedge clk)`, `|->`, `|=>`, `##N`, `disable iff` all fail to parse;
   hierarchical refs (e.g. `dut.count`) silently become implicit wires in the
   slang frontend. Workaround: clocked immediate asserts + shadow registers
   (with `initial` init, or the k-induction basecase picks an arbitrary
   power-up state and fails at step 1).
10. **Homebrew python is PEP 668 managed** → `python3 -m pip install --break-system-packages ...`.
11. **cocotb 2.x coverage**: the knob is `COCOTB_USER_COVERAGE=1` (`COVERAGE` was
    removed); Python-side coverage only works with Verilator.
12. **Two cocotb Makefiles sharing one build dir** (fifo vs uart tops) collide with
    "Can not find root handle" → `make clean` between them.
13. **pyuvm `run_test()` clears all singletons — ConfigDB included** → anything
    `uvm_config_db.set()` before `run_test()` is silently wiped; inject handles
    inside `build_phase` instead.
14. **z3 is hopeless for deep BMC on SERV** (bit-serial core, huge state space):
    it stalled >30 min at step 40 of a 41-step check. bitwuzla reaches the same
    step in ~2 s. Install it and set `solver bitwuzla` in the riscv-formal cfg.

## Licenses

- `serv/` — ISC (upstream olofk/serv, git submodule)
- `vendor/uvm/` — Apache-2.0 (Accellera UVM 2020-3.2 + Verilator test_regress DPI, vendored for reproducibility)
- Everything else — see commit history; design sources and scripts in this repo are provided as-is for reference.

See [CHANGELOG.md](CHANGELOG.md) ([中文](CHANGELOG.zh-CN.md)) for the full timeline.
