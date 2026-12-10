# sync_fifo — 同步 FIFO（验证目标规格）

## 概述

参数化同步 FIFO，无输出直通（show-ahead 不支持），读数据延迟 1 拍。纯数字逻辑，单时钟域。

## 参数

| 参数 | 默认 | 说明 |
|------|------|------|
| WIDTH | 8 | 数据位宽 |
| DEPTH | 16 | 深度（2 的幂），`AW = $clog2(DEPTH)` |

## 接口（clk 上升沿有效，低电平同步复位 rst_n）

| 信号 | 方向 | 位宽 | 说明 |
|------|------|------|------|
| clk | in | 1 | 时钟，上升沿 |
| rst_n | in | 1 | 低有效复位，异步声明、同步释放语义；复位时 wr_ptr/rd_ptr/count/rd_data 全部清零 |
| wr_en | in | 1 | 写请求 |
| wr_data | in | WIDTH | 写数据 |
| full | out | 1 | 满标志：count == DEPTH |
| rd_en | in | 1 | 读请求 |
| rd_data | out | WIDTH | 读数据（寄存器输出，见时序） |
| empty | out | 1 | 空标志：count == 0 |

## 行为规格

1. **写**：`wr_en && !full` 时，`wr_data` 写入 `mem[wr_ptr]`，`wr_ptr` +1（回绕），count +1。FIFO 满时写请求被忽略（无写入、无副作用）。
2. **读**：`rd_en && !empty` 时，`rd_data` 在**下一时钟沿**更新为 `mem[rd_ptr]`（读延迟 = 1 拍），`rd_ptr` +1（回绕），count -1。FIFO 空时读请求被忽略（rd_data 保持原值、指针不动）。
3. **同拍读写**：允许。count 按净变化更新（只写 +1，只读 -1，读写同时保持）。
4. **计数守恒**：任意时刻 `count <= DEPTH`，指针回绕正确，满/空标志与 count 严格一致。
5. **复位**：`rst_n` 拉低后一拍内 empty=1、full=0、rd_data=0；复位期间所有写读请求被忽略。

## 验证目标

- 功能正确性：FIFO 序（先写先读）、满/空边界、同拍读写、复位行为
- 覆盖率目标：空满翻转、count 0/DEPTH 边界、同拍读写组合、回绕路径
- 不变量（可用于断言）：empty ⇔ count==0；full ⇔ count==DEPTH；复位后 empty
