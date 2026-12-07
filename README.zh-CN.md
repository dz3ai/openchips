# openchips — 开源芯片设计栈端到端实测

[English](README.md) | [简体中文](README.zh-CN.md)

在真实机器上端到端验证开源芯片设计栈：RTL → GDS 物理实现、开源验证（Verilator 跑 UVM）、以及流片班次与市场情报。

配套「Open Source Chips」调研笔记（2026-11 第一轮）。

## 结果

| 方向 | 结果 |
|------|------|
| **RTL → GDS** | SERV RISC-V 核跑 IHP SG13G2，LibreLane 3.0.17：80 步 Classic 流程约 5 分钟。Magic/KLayout DRC **0 错误**，Netgen LVS **0 错误**，setup 裕量 **+10.44 ns** / hold 裕量 **+0.11 ns**（20 ns 时钟），天线违例 0。 |
| **Verilator 跑 UVM** | Verilator 5.054 + Accellera UVM 2020-3.2：最小测试 **PASSED**；完整 agent（sequence→sequencer→driver→monitor→scoreboard）驱动同步 FIFO：**105 次受限随机读，0 错误**。cocotb 2.1.0 旁路：2/2 测试，154 次读全部比对通过。 |
| **流片情报** | Tiny Tapeout 开放班次与定价（tile €70，最小 1 tile+PCB = €385）、2027 排期（IHP 回归）；wafer.space GF180MCU 档位价格（$2k/$4k/$7k，各 1000 颗 die）。 |

版图渲染（SERV，IHP SG13G2，559×578 µm）：

![SERV 版图](serv-librelane/serv-ihp-layout.png)

## 仓库结构

```
├── serv/                  → git 子模块：olofk/serv（ISC）—— 1A 的被测设计
├── serv-librelane/
│   ├── config.yaml        # LibreLane 配置（pdk::ihp-sg13g2 / pdk::sky130* 条件段）
│   ├── serv-ihp-layout.png
│   └── runs/serv-ihp-1/
│       ├── final/         # 签核视图：GDS、SDF、SPEF、网表、metrics、渲染图
│       └── flow.log       # 完整 80 步流程日志
├── uvm_trial/
│   ├── dut/sync_fifo.sv   # 8 位 × 16 深同步 FIFO（寄存器读出，延迟 1 拍）
│   ├── tb/fifo_tb.sv      # 完整 UVM 环境：流水线 negedge 采样 monitor + scoreboard
│   ├── tb/top.sv          # UVM 顶层（config_db + run_test + VCD 转储）
│   ├── tb/cocotb_top.sv   # cocotb 用的裸顶层
│   ├── tb/test_fifo_cocotb.py  # cocotb 2.x 测试（基础 + 随机对拍 Python 参考模型）
│   ├── tb/Makefile        # cocotb 2.x on Verilator
│   ├── formal/            # sync_fifo 的 SymbiYosys 形式性质（Phase 2C，进行中）
│   └── fifo_uvm.vcd      # UVM 仿真波形
└── vendor/uvm/            # UVM 2020-3.2 拼接源码 + Verilator DPI（Apache-2.0）
```

## 复现

### RTL → GDS（LibreLane，容器模式）

```bash
git clone --recurse-submodules https://github.com/dz3ai/openchips
cd openchips/serv-librelane
librelane --docker-mount "$(pwd)/.." --dockerized \
  -p ihp-sg13g2 -f classic -j 16 --run-tag serv-ihp config.yaml
```

依赖：`pip install librelane`、Docker 兼容引擎（podman 可用）、以及 **LibreLane 锁定版本**的 IHP SG13G2 PDK——版本看 `librelane/pdk_hashes.yaml`（`c4b8b4e5...`），用 `ciel` 获取。**不要用最新版 PDK**，其配置 schema 与 LibreLane 3.0.17 不兼容。

### Verilator 跑 UVM

```bash
cd uvm_trial
verilator --binary --vpi --timing -j 16 -Wno-fatal \
  +incdir+tb +incdir+../vendor/uvm \
  ../vendor/uvm/uvm_pkg_all_v2020_3_2_dpi.svh \
  ../vendor/uvm/v2020_3_2/dpi/uvm_dpi.cc \
  dut/sync_fifo.sv tb/fifo_tb.sv tb/top.sv \
  --top-module top --trace
./obj_dir/Vtop +UVM_TESTNAME=fifo_test   # → 0 错误
```

依赖：Verilator ≥ 5.052（UVM 支持）、PATH 里有 **z3**（`randomize()` 的约束求解器，缺了直接 `UVM_FATAL`）、GCC ≥ 11（C++20 协程）。

### cocotb 旁路

```bash
cd uvm_trial/tb && make    # SIM=verilator，2 个测试
```

### 实战踩坑（全部真实命中）

1. **国内网络拉 ghcr.io 卡死** → 用 `ghcr.1ms.run` / `ghcr.nju.edu.cn` 代理拉取，再 `podman tag` 改名。
2. **ciel fetch 卡死**（httpx 对 GitHub 跳转超时，curl 同 URL 正常）→ 本地镜像资产、改写 manifest URL、`--data-source static-web:http://127.0.0.1:8777`。
3. **`curl --max-time` 会截断大文件** → PDK tarball 一律 `zstd -t` 校验。
4. **Verilator 的 `randomize()` 依赖 z3** — 没装求解器直接 `UVM_FATAL`。
5. **协程在 `@(posedge)` 恢复后读到的是 NBA 后的值** → testbench monitor 一律 negedge 采样。
6. **复位释放前驱动的事务会被静默吞掉** → driver 里先 `wait (rst_n === 1)`。
7. `before` 是 SystemVerilog 保留字。
8. cocotb 2.x：`TOPLEVEL_LANG = verilog`（不是 `verilator`），且 `VERILOG_SOURCES` 必填。

### 许可证

- `serv/` — ISC（上游 olofk/serv，git 子模块）
- `vendor/uvm/` — Apache-2.0（Accellera UVM 2020-3.2 + Verilator test_regress DPI，为保证可复现而内嵌）
- 其余内容 — 见提交历史；本仓库的设计源码与脚本按"原样"提供，仅供参考。

完整时间线见 [CHANGELOG.zh-CN.md](CHANGELOG.zh-CN.md)（[English](CHANGELOG.md)）。
