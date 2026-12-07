# Changelog / 更新日志

All notable changes to this project are documented here.
本项目的全部重要变更记录于此。

Format based on [Keep a Changelog](https://keepachangelog.com/); dates in local time (UTC+8).

---

## [1.1.0] — 2026-12-07

### Added / 新增
- Bilingual README (English / 中文) with per-language reproduction guides. / 双语 README（英文/中文），各语言独立复现指南。
- `CHANGELOG.md` — this file. / 本文件。

### Changed / 变更
- `serv/` converted from a shallow clone to a proper git submodule (`olofk/serv`). / `serv/` 由浅克隆改为正式 git 子模块（`olofk/serv`）。
- Run artifacts pruned for hosting: per-step LibreLane intermediates and heavy binary views (odb/def/mag) dropped; all signoff views (GDS/SDF/SPEF/netlists/metrics/logs) retained. / 裁剪运行产物以利于托管：删除 LibreLane 各 step 中间产物与重型二进制视图（odb/def/mag），保留全部签核视图（GDS/SDF/SPEF/网表/metrics/日志）。

### Fixed / 修复
- Removed ~2.2 GB of Verilator build trees (`obj_dir`, `obj_dir_dbg`, `sim_build`) from the working tree. / 工作区移除约 2.2 GB 的 Verilator 编译产物（`obj_dir`、`obj_dir_dbg`、`sim_build`）。

---

## [1.0.0] — 2026-12-04

### Added / 新增
- **RTL → GDS pipeline, verified** / **RTL → GDS 流程验证**：
  - LibreLane config for SERV (`serv_rf_top`) on IHP SG13G2, with a ready `pdk::sky130*` override section. / SERV 在 IHP SG13G2 上的 LibreLane 配置，含 `pdk::sky130*` 备用条件段。
  - Full signoff run `serv-ihp-1`: Magic/KLayout DRC 0 errors, Netgen LVS 0 errors / 0 device differences, setup WS +10.44 ns, hold WS +0.11 ns @ 20 ns, 0 antenna violations; GDS/SDF/SPEF/netlists/metrics/layout render committed. / 完整签核运行：Magic/KLayout DRC 0 错误、Netgen LVS 0 错误 / 0 器件差异、setup WS +10.44 ns、hold WS +0.11 ns（20 ns 时钟）、天线违例 0；GDS/SDF/SPEF/网表/metrics/版图渲染均已提交。
- **UVM on Verilator, verified** / **Verilator 跑 UVM 验证**：
  - Sync FIFO DUT (8-bit × 16, registered read) + full UVM environment (pipelined negedge-sampled monitor, reference-model scoreboard). / 同步 FIFO DUT（8 位 × 16，寄存器读出）+ 完整 UVM 环境（流水线 negedge 采样 monitor、参考模型 scoreboard）。
  - Result: 105 constrained-random reads, 0 errors; waveform `fifo_uvm.vcd`. / 结果：105 次受限随机读 0 错误；波形 `fifo_uvm.vcd`。
  - cocotb 2.1.0 side-path: basic + randomized tests vs Python reference model, 154 reads verified. / cocotb 2.1.0 旁路：基础 + 随机对拍 Python 参考模型，154 次读验证通过。
  - Vendored UVM 2020-3.2 sources + Verilator DPI (`vendor/uvm/`, Apache-2.0). / 内嵌 UVM 2020-3.2 源码 + Verilator DPI（`vendor/uvm/`，Apache-2.0）。
- **Tapeout intelligence** / **流片情报**（data as of 2026-12-04 / 数据截至 2026-12-04）:
  - Tiny Tapeout: 4 open GF180MCU shuttles closing 2026-12-07; pricing (tile €70; 1 tile + PCB = €385 min); 2027 schedule with IHP return (TTIHP27a, March). / Tiny Tapeout：4 个开放 GF180MCU 班次（2026-12-07 截止）；定价（tile €70；1 tile+PCB 最小 €385）；2027 排期含 IHP 回归（TTIHP27a，3 月）。
  - wafer.space GF180MCU Run 3 slot pricing: quarter $2k / half $4k / full $7k Early Bird (1,000 dies each). / wafer.space GF180MCU Run 3 档位价：quarter $2k / half $4k / full $7k（Early Bird，各 1000 dies）。
- Environment setup notes (Python 3.15 compatibility patches, toolchain pins). / 环境搭建笔记（Python 3.15 兼容补丁、工具链版本锚点）。

### Verified environment / 已验证环境
- Podman 5.7.0 · LibreLane 3.0.17 (image 5.77 GB) · IHP SG13G2 PDK `c4b8b4e5` · sky130 PDK `8afc8346` · Verilator 5.054 · Yosys 0.71 · sby 0.71 · cocotb 2.1.0 · fusesoc 2.4.7 · ciel 2.6.1 · z3 5.4.1

---

## [0.2.0] — 2026-12-01

### Added / 新增
- Phase 0 toolchain installed and recorded: brew (verilator/yosys/sby) + pip (cocotb/fusesoc/librelane/ciel) + apt (magic/klayout/netgen-lvs). / Phase 0 工具链安装并记录：brew（verilator/yosys/sby）+ pip（cocotb/fusesoc/librelane/ciel）+ apt（magic/klayout/netgen-lvs）。
- Python 3.15 compatibility fixes documented: PyYAML 6.0.4 (restores C loader), simplesat `re.Scanner` patch (capturing groups banned), `COCOTB_IGNORE_PYTHON_REQUIRES=1`. / Python 3.15 兼容修复记录：PyYAML 6.0.4（找回 C loader）、simplesat `re.Scanner` 补丁（禁用捕获组）、`COCOTB_IGNORE_PYTHON_REQUIRES=1`。
- Verilator UVM trial: minimal UVM 2020-3.2 test PASSED; three root-cause fixes found (external z3 solver dependency; coroutine NBA sampling race → negedge sampling; reset-phase transaction loss → wait for `rst_n`). / Verilator UVM 实测：最小 UVM 2020-3.2 测试 PASSED；定位三个根因（外部 z3 求解器依赖；协程 NBA 采样竞态 → 改 negedge 采样；复位期事务丢失 → 等待 `rst_n`）。

---

## [0.1.0] — 2026-11-26

### Added / 新增
- Project established from the "Open Source Chips" survey (2026-11-25): three ideas — LibreLane+IHP RTL→GDS, Verilator UVM trial, Tiny Tapeout pricing check. / 项目立项，源自「Open Source Chips」调研（2026-11-25）：三条 idea——LibreLane+IHP RTL→GDS、Verilator UVM 实测、Tiny Tapeout 价格核对。
- Implementation plan with phases, dependency graph and decision points. / 实施计划：分阶段、依赖关系图、决策点。
