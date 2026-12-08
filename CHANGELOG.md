# Changelog

[English](CHANGELOG.md) | [简体中文](CHANGELOG.zh-CN.md)

All notable changes to this project are documented here. Dates in local time (UTC+8).

Format based on [Keep a Changelog](https://keepachangelog.com/).

---

## [1.3.0] — 2026-12-08

### Added
- **Phase 2E: open-source signoff gap assessment** (`signoff_audit/`), four gaps measured on sky130 (SERV run 4 + dedicated probes):
  - **Parasitic extraction ✅ (essentially closed)**: OpenRCX (`extract_parasitics`) on SERV run 4 — 7325 nets, 100% wire coverage, coupling caps 56558/57014/57794 (min/nom/max), rsegs 31405/32339/41259, ~0.9 s/corner, 149 MiB peak; 3 corners via `rules.openrcx.sky130A.{min,nom,max}.calibre`; SPEF→SDF→STA chain intact. Disproves the stale "SPEF unlikely to comprehend coupling" claim. Accuracy vs StarRC/QRC **unevaluable** (no commercial tooling locally).
  - **CDC ❌ (fully open)**: planted-defect design `signoff_audit/cdc/cdc_sensitive.v` (3 real register-to-register crossings + 2 correct constructs). verilator `--lint-only -Wall` and yosys `check` detect **0/3**; cdc_snitch (BerkeleyLab Bedrock, best open tool, "crude WIP") detects **0/3** and **false-positives** the correct gray-coded pointer (→ BAD). Root cause: its CDC class needs a manual `magic_cdc` attribute, never set → unplanned crossings default to OKX.
  - **UPF low-power ❌ (fully open)**: OpenROAD `read_upf` parses domain/switch/isolation/LS/voltage; `write_upf` round-trips a no-switch UPF, but **segfaults (Signal 11)** whenever a power switch is present (`UPFWriter::writePowerSwitchPortMap → dbMaster::getMaster`); `assign_power_net`/`assign_ground_net` → `ODB-0329 group does not exist`; IEEE 1801 supply infra missing (issue #5617, open); not wired into automated P&R.
  - **Dynamic IR/EM ❌ (open)**: OpenROAD `analyze_power_grid` is static-only (run 4: VPWR worst 0.04%, VGND 0.02% @ nom, 7.01 mW); ToolLimitations confirms no Voltus/RedHawk counterpart; dynamic signoff exists only as proprietary Cadence Voltus / Synopsys RedHawk-SC. Recorded as a knowledge note.
- `vendor/cdc_snitch/` — vendored BerkeleyLab/Bedrock `cdc_snitch.py` + `cdc_snitch_proc.ys` (BSD-3, unmodified) with ATTRIBUTION, used for the 2E CDC probe.
- README / README.zh-CN: new "Signoff gap (2E)" Results row; repo-layout updated with `signoff_audit/` and `vendor/cdc_snitch/`.

### Verdict
Of the four signoff gaps only parasitic extraction has a usable open tool; CDC, UPF, and dynamic IR/EM are fully open. A SERV-class single-clock-domain design is genuinely served by the open flow (run 4 signs off all-green); multi-clock-domain / multi-voltage / high-toggle designs require commercial signoff.

---

## [1.2.0] — 2026-12-08

### Added
- **Phase 2C: open-source verification ecosystem, all four tracks done**:
  - **Formal verification**: `uvm_trial/formal/` — sby 0.71 + Yosys 0.71 + z3, all 9 sync_fifo properties proved by k-induction; mutant testing (write-guard-removed / read-guard-removed mutants each killed by a distinct property → suite is non-vacuous).
  - **Coverage**: cocotb 2.x `COCOTB_USER_COVERAGE=1` on Verilator — sync_fifo 98%, UART loopback 99%, UART io-bang 99%, TOTAL 99% (100% statements).
  - **pyuvm testbench**: `uvm_trial/pyuvm_tb/` — pyuvm 5.0 full UVM component model in pure Python (test→env→agent+scoreboard), 3 sequences, 132 writes + 132 reads checked against reference model, 0 errors.
  - **riscv-formal on SERV**: `vendor/riscv-formal` @ 07f1eed (git-ignored); local adaptation tracked in `riscv_formal/` (serv_local.cfg / wrapper_serv.sv / run_batch.sh + README), retargeted at upstream `serv_rf_top` (W=4): **43/43 checks PASS** (RVFI register consistency + 38 RV32I instruction checks + causal/unique/pc/liveness), full suite ~10 min with bitwuzla; mutant-validated (ALU off-by-one → insn_add check FAILS with counterexample) → suite non-vacuous.
- README / README.zh-CN: new Reproduce sections for formal, coverage, pyuvm, riscv-formal; gotchas 9–14 added (yosys 0.71 SVA subset, PEP 668 pip, cocotb coverage knob, shared build-dir collision, pyuvm ConfigDB wiped by run_test, z3 impractical for deep BMC on SERV → bitwuzla).

### Changed
- `.gitignore`: add `vendor/riscv-formal/` (tool clone; version pin documented in README).

---

## [1.1.0] — 2026-12-07

### Added
- Bilingual documentation as separate files with cross-links: `README.md` / `README.zh-CN.md`, `CHANGELOG.md` / `CHANGELOG.zh-CN.md`.
- `CHANGELOG.md` — this file.
- Formal verification kickoff (Phase 2C): SymbiYosys property set for `sync_fifo` (`uvm_trial/formal/`) — combinational empty/full mutex, no-overflow/underflow, rw-at-empty, rd_data-hold invariants + reachability covers; mutant-testing harness.

### Changed
- `serv/` converted from a shallow clone to a proper git submodule (`olofk/serv`).
- Run artifacts pruned for hosting: per-step LibreLane intermediates and heavy binary views (odb/def/mag) dropped; all signoff views (GDS/SDF/SPEF/netlists/metrics/logs) retained.

### Fixed
- Removed ~2.2 GB of Verilator build trees (`obj_dir`, `obj_dir_dbg`, `sim_build`) from the working tree.

---

## [1.0.0] — 2026-12-04

### Added
- **RTL → GDS pipeline, verified**:
  - LibreLane config for SERV (`serv_rf_top`) on IHP SG13G2, with a ready `pdk::sky130*` override section.
  - Full signoff run `serv-ihp-1`: Magic/KLayout DRC 0 errors, Netgen LVS 0 errors / 0 device differences, setup WS +10.44 ns, hold WS +0.11 ns @ 20 ns, 0 antenna violations; GDS/SDF/SPEF/netlists/metrics/layout render committed.
- **UVM on Verilator, verified**:
  - Sync FIFO DUT (8-bit × 16, registered read) + full UVM environment (pipelined negedge-sampled monitor, reference-model scoreboard).
  - Result: 105 constrained-random reads, 0 errors; waveform `fifo_uvm.vcd`.
  - cocotb 2.1.0 side-path: basic + randomized tests vs Python reference model, 154 reads verified.
  - Vendored UVM 2020-3.2 sources + Verilator DPI (`vendor/uvm/`, Apache-2.0).
- **Tapeout intelligence** (data as of 2026-12-04):
  - Tiny Tapeout: 4 open GF180MCU shuttles closing 2026-12-07; pricing (tile €70; 1 tile + PCB = €385 min); 2027 schedule with IHP return (TTIHP27a, March).
  - wafer.space GF180MCU Run 3 slot pricing: quarter $2k / half $4k / full $7k Early Bird (1,000 dies each).
- Environment setup notes (Python 3.15 compatibility patches, toolchain pins).

### Verified environment
- Podman 5.7.0 · LibreLane 3.0.17 (image 5.77 GB) · IHP SG13G2 PDK `c4b8b4e5` · sky130 PDK `8afc8346` · Verilator 5.054 · Yosys 0.71 · sby 0.71 · cocotb 2.1.0 · fusesoc 2.4.7 · ciel 2.6.1 · z3 5.4.1

---

## [0.2.0] — 2026-12-01

### Added
- Phase 0 toolchain installed and recorded: brew (verilator/yosys/sby) + pip (cocotb/fusesoc/librelane/ciel) + apt (magic/klayout/netgen-lvs).
- Python 3.15 compatibility fixes documented: PyYAML 6.0.4 (restores C loader), simplesat `re.Scanner` patch (capturing groups banned), `COCOTB_IGNORE_PYTHON_REQUIRES=1`.
- Verilator UVM trial: minimal UVM 2020-3.2 test PASSED; three root-cause fixes found (external z3 solver dependency; coroutine NBA sampling race → negedge sampling; reset-phase transaction loss → wait for `rst_n`).

---

## [0.1.0] — 2026-11-26

### Added
- Project established from the "Open Source Chips" survey (2026-11-25): three ideas — LibreLane+IHP RTL→GDS, Verilator UVM trial, Tiny Tapeout pricing check.
- Implementation plan with phases, dependency graph and decision points.
