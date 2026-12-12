# uart — UART 收发器（验证目标规格）

## 概述

8N1 UART（无校验位、1 停止位），发送器 uart_tx 与接收器 uart_rx 由顶层 `uart`（原 uart_top，为避开 picker wrapper 命名冲突于 2026-12-11 更名） 组合。波特率 = clk / baud_div。纯数字逻辑，单时钟域。Verilog-2001，无厂商原语。

## 参数

| 参数 | 位置 | 默认 | 说明 |
|------|------|------|------|
| BDW | uart_tx/uart_rx | 16 | baud_div 位宽 |
| LOOPBACK | uart | 0 | 1=内部环回（txd 直连接收路径）；0=rxd 为顶层输入，外部驱动 |

**仿真建议**：用小 baud_div（如 4–16）加速仿真；跨波特率容差不在本轮范围。

## 顶层接口（clk 上升沿，rst_n 低有效异步复位）

| 信号 | 方向 | 位宽 | 说明 |
|------|------|------|------|
| clk | in | 1 | 时钟 |
| rst_n | in | 1 | 低有效异步复位；释放同步由测试环境负责（与 sync_fifo 同约定） |
| baud_div | in | 16 | 每比特时钟数（≥2；=1 时 half=0，中点采样退化，**本轮视为非法配置，不验证**） |
| start | in | 1 | TX 启动脉冲；**busy 期间被忽略** |
| tx_data | in | 8 | 发送数据 |
| txd | out | 1 | 串行输出，空闲高 |
| tx_done | out | 1 | 停止位结束时 1 拍脉冲 |
| tx_busy | out | 1 | TX 忙 |
| rxd | in | 1 | 串行输入（LOOPBACK=1 时无效） |
| rx_data | out | 8 | 接收数据（rx_done 拍有效） |
| rx_done | out | 1 | 收到合法帧的 1 拍脉冲 |
| rx_err | out | 1 | 帧错误脉冲（停止位非高） |
| rx_busy | out | 1 | RX 忙 |

## TX 行为规格

1. **帧格式**：起始位(0) + 8 数据位（LSB first）+ 停止位(1)，共 10 bit，每 bit 持续 baud_div 个 clk。
2. **启动**：空闲（n==0）且 start=1 的当拍装载移位寄存器并立即输出起始位。busy 期间 start 被忽略（不缓存、不排队）。
3. **tx_done**：停止位时长计满的那拍为 1，随后回 0（单拍脉冲）。
4. **空闲电平**：n==0 时 txd 恒 1。

## RX 行为规格

1. **同步器**：rxd 经 2 级 FF 打拍（rxd_m→rxd_s），所有状态机只看 rxd_s。亚稳态窗口属物理层，RTL 仿真不建模、出域处置。
2. **起始检测**：idle 态采样到 rxd_s 为**低电平**即进入起始位中点计数（电平检测；对真实下降沿等效，1 拍毛刺由中点复核拒绝——中点处 rxd_s 仍为低才进入数据采样，否则回到 idle）。实现见 uart_rx.v st==0 → st==1（"wait for falling edge" 的源码注释为历史措辞，行为以本条为准）。
3. **采样点**：起始位中点后每 full baud_div 采一位，共 8 位 LSB first；再计到停止位中点检查 rxd_s==1。
4. **rx_done / rx_err**：停止位检查通过 → rx_done 单拍脉冲 + rx_data 更新；停止位为 0 → rx_err 单拍脉冲，rx_data 不保证。
5. busy 期间新起始沿被自然忽略（状态机非 idle）。

## 复位行为

rst_n 低电平一拍内：txd=1、tx_busy=0、tx_done=0、rx_done=0、rx_err=0、rx_busy=0、rx_data=0。复位期间串行输入变化不产生副作用。

## 验证目标与覆盖率

- TX：单帧发送数据正确性（含 0x00/0xFF/LSB-first 位序）、busy 全程、done 脉冲宽度、busy 期间 start 忽略
- RX（LOOPBACK=1 优先）：环回收发一致性；LOOPBACK=0 位序驱动可作二级目标
- RX 错误路径：停止位被拉低 → rx_err
- 覆盖率目标：帧数据全值域采样（0x00/0xFF/随机）、baud_div 至少两档、busy/收发交叠场景
- **明确出域**：亚稳态、波特率容差、parity、多停止位、flow control
