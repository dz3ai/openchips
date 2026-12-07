# 更新日志

[English](CHANGELOG.md) | [简体中文](CHANGELOG.zh-CN.md)

本项目的全部重要变更记录于此。日期为本地时间（UTC+8）。

格式参照 [Keep a Changelog](https://keepachangelog.com/)。

---

## [1.2.0] — 2026-12-08

### 新增
- **Phase 2C 开源验证生态实测**（四项全部完成）：
  - **形式验证**：`uvm_trial/formal/` — sby 0.71 + Yosys 0.71 + z3，sync_fifo 9 条性质全部由 k-induction 证明；mutant 验证（去写守卫/去读守卫两个变异体各被不同性质杀掉，证明性质集非空洞）。
  - **覆盖率**：cocotb 2.x `COCOTB_USER_COVERAGE=1`（Verilator）— sync_fifo 98%、UART loopback 99%、UART io-bang 99%，TOTAL 99%（语句 100%）。
  - **pyuvm 测试台**：`uvm_trial/pyuvm_tb/` — pyuvm 5.0 纯 Python 完整 UVM 组件模型（test→env→agent+scoreboard），3 条 sequence，132 写 + 132 读对拍参考模型 0 错误。
  - **riscv-formal 验证 SERV**：`vendor/riscv-formal` @ 07f1eed（git-ignore），本地适配以追踪文件形式放在 `riscv_formal/`（serv_local.cfg / wrapper_serv.sv / run_batch.sh + README），重定向到上游 `serv_rf_top`（W=4）：**43/43 检查全部 PASS**（RVFI 寄存器一致性 + 38 条 RV32I 指令检查 + causal/unique/pc/liveness），bitwuzla 全套约 10 分钟；mutant 验证（ALU 差一错误 → insn_add 带反例 FAIL）证明检查集非空洞。
- README / README.zh-CN：新增形式验证、覆盖率、pyuvm、riscv-formal 复现章节；踩坑新增 9–14（yosys 0.71 SVA 子集、PEP 668 pip、cocotb 覆盖率开关、build 目录冲突、pyuvm ConfigDB 被 run_test 清空、z3 对 SERV 深 BMC 不可行 → bitwuzla）。

### 变更
- `.gitignore`：新增 `vendor/riscv-formal/`（工具 clone，pin 版本号写入 README）。

---

## [1.1.0] — 2026-12-07

### 新增
- 双语文档拆分为独立文件并互相链接：`README.md` / `README.zh-CN.md`，`CHANGELOG.md` / `CHANGELOG.zh-CN.md`。
- `CHANGELOG.md` — 本文件（英文版）。
- 形式验证启动（Phase 2C）：`sync_fifo` 的 SymbiYosys 性质集（`uvm_trial/formal/`）——组合逻辑 empty/full 互斥、无溢出/下溢、空拍读写、rd_data 保持等不变式 + 可达性 cover；变异测试框架。

### 变更
- `serv/` 由浅克隆改为正式 git 子模块（`olofk/serv`）。
- 裁剪运行产物以利于托管：删除 LibreLane 各 step 中间产物与重型二进制视图（odb/def/mag），保留全部签核视图（GDS/SDF/SPEF/网表/metrics/日志）。

### 修复
- 工作区移除约 2.2 GB 的 Verilator 编译产物（`obj_dir`、`obj_dir_dbg`、`sim_build`）。

---

## [1.0.0] — 2026-12-04

### 新增
- **RTL → GDS 流程验证**：
  - SERV（`serv_rf_top`）在 IHP SG13G2 上的 LibreLane 配置，含 `pdk::sky130*` 备用条件段。
  - 完整签核运行 `serv-ihp-1`：Magic/KLayout DRC 0 错误、Netgen LVS 0 错误 / 0 器件差异、setup WS +10.44 ns、hold WS +0.11 ns（20 ns 时钟）、天线违例 0；GDS/SDF/SPEF/网表/metrics/版图渲染均已提交。
- **Verilator 跑 UVM 验证**：
  - 同步 FIFO DUT（8 位 × 16，寄存器读出）+ 完整 UVM 环境（流水线 negedge 采样 monitor、参考模型 scoreboard）。
  - 结果：105 次受限随机读 0 错误；波形 `fifo_uvm.vcd`。
  - cocotb 2.1.0 旁路：基础 + 随机对拍 Python 参考模型，154 次读验证通过。
  - 内嵌 UVM 2020-3.2 源码 + Verilator DPI（`vendor/uvm/`，Apache-2.0）。
- **流片情报**（数据截至 2026-12-04）：
  - Tiny Tapeout：4 个开放 GF180MCU 班次（2026-12-07 截止）；定价（tile €70；1 tile+PCB 最小 €385）；2027 排期含 IHP 回归（TTIHP27a，3 月）。
  - wafer.space GF180MCU Run 3 档位价：quarter $2k / half $4k / full $7k（Early Bird，各 1000 dies）。
- 环境搭建笔记（Python 3.15 兼容补丁、工具链版本锚点）。

### 已验证环境
- Podman 5.7.0 · LibreLane 3.0.17（镜像 5.77 GB）· IHP SG13G2 PDK `c4b8b4e5` · sky130 PDK `8afc8346` · Verilator 5.054 · Yosys 0.71 · sby 0.71 · cocotb 2.1.0 · fusesoc 2.4.7 · ciel 2.6.1 · z3 5.4.1

---

## [0.2.0] — 2026-12-01

### 新增
- Phase 0 工具链安装并记录：brew（verilator/yosys/sby）+ pip（cocotb/fusesoc/librelane/ciel）+ apt（magic/klayout/netgen-lvs）。
- Python 3.15 兼容修复记录：PyYAML 6.0.4（找回 C loader）、simplesat `re.Scanner` 补丁（禁用捕获组）、`COCOTB_IGNORE_PYTHON_REQUIRES=1`。
- Verilator UVM 实测：最小 UVM 2020-3.2 测试 PASSED；定位三个根因（外部 z3 求解器依赖；协程 NBA 采样竞态 → 改 negedge 采样；复位期事务丢失 → 等待 `rst_n`）。

---

## [0.1.0] — 2026-11-26

### 新增
- 项目立项，源自「Open Source Chips」调研（2026-11-25）：三条 idea——LibreLane+IHP RTL→GDS、Verilator UVM 实测、Tiny Tapeout 价格核对。
- 实施计划：分阶段、依赖关系图、决策点。
