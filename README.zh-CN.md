# openchips — 开源芯片设计栈端到端实测

[English](README.md) | [简体中文](README.zh-CN.md)

在真实机器上端到端验证开源芯片设计栈：RTL → GDS 物理实现、开源验证（Verilator 跑 UVM）、以及流片班次与市场情报。

配套「Open Source Chips」调研笔记（2026-11 第一轮）。

## 结果

| 方向 | 结果 |
|------|------|
| **RTL → GDS** | SERV RISC-V 核跑 IHP SG13G2，LibreLane 3.0.17：80 步 Classic 流程约 5 分钟。Magic/KLayout DRC **0 错误**，Netgen LVS **0 错误**，setup 裕量 **+10.44 ns** / hold 裕量 **+0.11 ns**（20 ns 时钟），天线违例 0。 |
| **Verilator 跑 UVM** | Verilator 5.054 + Accellera UVM 2020-3.2：最小测试 **PASSED**；完整 agent（sequence→sequencer→driver→monitor→scoreboard）驱动同步 FIFO：**105 次受限随机读，0 错误**。cocotb 2.1.0 旁路：2/2 测试，154 次读全部比对通过。 |
| **形式验证（SymbiYosys）** | Yosys 0.71 + sby 0.71 + z3：sync_fifo **9 条性质全部由 k-induction 证明**（无溢出/下溢、full/empty 互斥、empty 时读写、rd_data 保持 + cover）。mutant 验证：注入 2 个 bug 各被不同性质杀掉 → 性质集非空洞。 |
| **覆盖率（cocotb 2.x）** | `COCOTB_USER_COVERAGE=1` 跑 Verilator：sync_fifo **98%**、UART loopback **99%**、UART io-bang **99%** → **TOTAL 99%**（语句 100%；4 个 partial branch 全是永不触发的防御性守卫）。 |
| **pyuvm 5.0** | 纯 Python 完整 UVM 组件模型（test→env→agent+scoreboard、pull 模式 driver、每拍 monitor）：3 条 sequence（随机/灌满/排空），**132 写 + 132 读对拍参考模型，0 错误**。 |
| **riscv-formal 验证 SERV** | riscv-formal @ 07f1eed 适配上游 `serv_rf_top`（W=4，`RISCV_FORMAL` RVFI）：**43/43 检查全部 PASS**（RVFI 寄存器一致性 + 38 条 RV32I 指令检查 + causal/unique/pc/liveness），bitwuzla 全套约 10 分钟（z3 不可行）。mutant 验证：注入 ALU 差一错误 → `insn_add` 检查带反例 FAIL。 |
| **流片情报** | Tiny Tapeout 开放班次与定价（tile €70，最小 1 tile+PCB = €385）、2027 排期（IHP 回归）；wafer.space GF180MCU 档位价格（$2k/$4k/$7k，各 1000 颗 die）。 |
| **签核缺口（2E）** | 在 sky130（SERV run 4 + 专项探针）实测 4 个签核缺口。**寄生提取 ✅** OpenRCX：7325 nets、100% wire 覆盖、5.6 万+ 耦合电容、3 corner、~0.9 s/corner（精度对标 StarRC 本地不可评估）。**CDC ❌** 植入缺陷设计：verilator/yosys 检出 0/3；cdc_snitch（最佳开源工具）0/3 且对正确 gray code 误报。**UPF ❌** `read_upf` 可解析，但 `write_upf` 遇任何 power switch 即段错误；`assign_power_net` → ODB-0329；缺 IEEE 1801 supply 设施（#5617）。**动态 IR/EM ❌** OpenROAD 仅静态（VPWR 0.04%）；动态需商用 Voltus/RedHawk。 |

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
│   ├── formal/            # sync_fifo 的 SymbiYosys 形式性质
│   │   ├── sync_fifo.sby      # prove 工程（smtbmc z3，k-induction）
│   │   ├── sync_fifo_props.sv # 9 条性质，yosys-0.71 兼容 SVA 子集
│   │   └── mutant/{A,B}/      # mutant 验证（去写守卫 / 去读守卫）
│   ├── pyuvm_tb/          # pyuvm 5.0 UVM 风格测试台（纯 Python）
│   └── fifo_uvm.vcd      # UVM 仿真波形
├── riscv_formal/          # riscv-formal 对上游 SERV 的适配（cfg/wrapper/批量脚本）
├── signoff_audit/         # 2E 签核缺口探针：cdc/（植入缺陷设计 + 报告）、upf/（OpenROAD UPF 回写 + 段错误复现）、rcx/ + irdrop_em/（指向 run 4）
├── vendor/uvm/            # UVM 2020-3.2 拼接源码 + Verilator DPI（Apache-2.0）
└── vendor/cdc_snitch/     # vendored BerkeleyLab/Bedrock cdc_snitch（BSD-3），供 2E CDC 探针
```

`vendor/riscv-formal/` 是工具 clone（pin @ `07f1eed`，已 git-ignore）；本地适配
以追踪文件形式放在 `riscv_formal/`（见其 README）。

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

### 形式验证（SymbiYosys）

```bash
cd uvm_trial/formal
sby -f sync_fifo.sby       # → 9/9 性质 PASS（k-induction：basecase + induction）
# mutant 验证（可选，各约 1 分钟）：
cd mutant/A && sby -f mutant.sby   # 去写守卫 → 被 a_full_recovers 杀掉
cd ../B      && sby -f mutant.sby   # 去读守卫 → 被 a_no_underflow 杀掉
```

需要 yosys ≥ 0.71 和 SMT 求解器（这里是 `z3`；engine 行是 `smtbmc z3`——
yosys-smtbmc 的第一个位置参数）。性质文件只用了 yosys 0.71 真正支持的 SVA
子集（见踩坑）。

### 覆盖率（cocotb 2.x）

```bash
cd uvm_trial/tb
COCOTB_USER_COVERAGE=1 make          # 每个测试一个 .coverage 数据库
python3 -m coverage combine && python3 -m coverage report -m
```

cocotb 2.x 改了开关名：`COCOTB_USER_COVERAGE`（旧的 `COVERAGE=1` 已移除）。
Python 侧覆盖率只在 Verilator 上可用，Icarus 不行。

### pyuvm 测试台

```bash
cd uvm_trial/pyuvm_tb && make    # Verilator + cocotb 2.x + pyuvm 5.0
```

pip 提示：PEP 668 "externally managed" 的 Python（如 Homebrew）要用
`python3 -m pip install --break-system-packages pyuvm coverage`。

### riscv-formal 验证 SERV

```bash
cd vendor/riscv-formal && git clone https://github.com/olofk/riscv-formal.git   # @ 07f1eed
cd cores/serv
ln -sfn ../../../../serv serv-src                    # 上游 serv 子模块当 "serv-src"
cp ../../../riscv_formal/{serv_local.cfg,wrapper_serv.sv} .
python3 ../../checks/genchecks.py serv_local          # 43 个检查，solver bitwuzla
cp ../../../riscv_formal/run_batch.sh serv_local/ && cd serv_local
./run_batch.sh                                       # 全部 43 个检查，-P2，约 2 小时
# 或单个检查：sby -f reg_ch0.sby                      # RVFI 寄存器一致性 → 5 分钟 PASS
```

上游 `cores/serv` 配置指向 `qerv_*`（servile）RTL，而它已并入 olofk/serv 成为
参数化的 `serv_*` 模块——追踪在 `riscv_formal/wrapper_serv.sv` + `serv_local.cfg`
里的本地适配把它重定向到上游 `serv_rf_top`（W=4）。`RISCV_FORMAL` 宏由生成的
`defines.sv` 注入。**用 bitwuzla，别用 z3**（见踩坑）。详见
[`riscv_formal/README.md`](riscv_formal/README.md)。

### 实战踩坑（全部真实命中）

1. **国内网络拉 ghcr.io 卡死** → 用 `ghcr.1ms.run` / `ghcr.nju.edu.cn` 代理拉取，再 `podman tag` 改名。
2. **ciel fetch 卡死**（httpx 对 GitHub 跳转超时，curl 同 URL 正常）→ 本地镜像资产、改写 manifest URL、`--data-source static-web:http://127.0.0.1:8777`。
3. **`curl --max-time` 会截断大文件** → PDK tarball 一律 `zstd -t` 校验。
4. **Verilator 的 `randomize()` 依赖 z3** — 没装求解器直接 `UVM_FATAL`。
5. **协程在 `@(posedge)` 恢复后读到的是 NBA 后的值** → testbench monitor 一律 negedge 采样。
6. **复位释放前驱动的事务会被静默吞掉** → driver 里先 `wait (rst_n === 1)`。
7. `before` 是 SystemVerilog 保留字。
8. cocotb 2.x：`TOPLEVEL_LANG = verilog`（不是 `verilator`），且 `VERILOG_SOURCES` 必填。
9. **yosys 0.71 只支持 SVA 的一个子集**：`assert/assume/cover property (<布尔>)` 可用，
   但 `@(posedge clk)`、`|->`、`|=>`、`##N`、`disable iff` 全部解析失败；层次化引用
   （如 `dut.count`）在 slang 前端会静默变成隐式 wire。对策：时钟触发的立即断言 +
   影子寄存器（必须带 `initial` 初值，否则 k-induction basecase 会任选上电状态、
   第 1 步就挂）。
10. **Homebrew Python 受 PEP 668 管控** → `python3 -m pip install --break-system-packages ...`。
11. **cocotb 2.x 覆盖率开关是 `COCOTB_USER_COVERAGE=1`**（`COVERAGE` 已移除）；
    Python 侧覆盖率只在 Verilator 上生效。
12. **两个共用同一 build 目录的 cocotb Makefile**（fifo 顶层 vs uart 顶层）会报
    "Can not find root handle" → 切换前 `make clean`。
13. **pyuvm 的 `run_test()` 会清空所有单例（包括 ConfigDB）** → 在 `run_test()` 之前
    `uvm_config_db.set()` 的东西会被静默冲掉；句柄要在 `build_phase` 里注入。
14. **z3 对 SERV 的深 BMC 无能为力**（bit-serial 核，状态空间巨大）：41 步检查的
    step 40 卡了 30+ 分钟。bitwuzla 到同一步只需约 2 秒。装好后在 riscv-formal
    cfg 里写 `solver bitwuzla`。

### 许可证

- `serv/` — ISC（上游 olofk/serv，git 子模块）
- `vendor/uvm/` — Apache-2.0（Accellera UVM 2020-3.2 + Verilator test_regress DPI，为保证可复现而内嵌）
- 其余内容 — 见提交历史；本仓库的设计源码与脚本按"原样"提供，仅供参考。

完整时间线见 [CHANGELOG.zh-CN.md](CHANGELOG.zh-CN.md)（[English](CHANGELOG.md)）。
