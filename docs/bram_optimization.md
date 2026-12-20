# BRAM 行缓存优化 / BRAM line-buffer optimization

## 从级联到交替写入

旧结构每次接收像素时将 RAM 1 的同列数据写入 RAM 2，再把当前像素写入 RAM 1。旧综合结果中，两行缓存没有映射到 BRAM，主要消耗 LUT 和触发器。

新结构在有效像素到来时同步读取两个 bank 的同一列。偶数行只写 bank 1，奇数行只写 bank 2。当前写入的 bank 在同地址读写时必须返回**写入前的值（Read First）**，即前两行的像素；另一 bank 提供上一行像素。当前像素与 x、y、valid 延迟一拍，再与 RAM 读值组装成窗口的右列。每行 x=0 时清掉窗口左两列；x、y 都至少为 2 时才输出窗口，中心坐标为 (x−1, y−1)。

The two banks are read synchronously. Row parity selects the write bank and then selects which old value is two rows back. This design depends on old-data (Read First) behavior for a same-address collision. An aligned pixel/coordinate/valid register adds latency without reducing acceptance of back-to-back valid pixels. The memories are not cleared on reset; valid alignment and window state are reset. For legal raster input, the first two rows of the new frame overwrite prior history before any valid window is emitted.

## Vivado 综合阶段对比

以下是作者记录的同阶段、同模块对比，不与最终布线结果混算。旧基线没有在此次回归中重跑。

| `line_buffer_3x3` resource | Before | BRAM optimization |
|---|---:|---:|
| LUT | 2,913 | 125 |
| FF | 10,332 | 120 |
| RAMB18 | 0 | 2 |

LUT 减少约 95.71%，FF 减少约 98.84%。最终实现的分模块统计见[时序优化记录](timing_optimization.md)。XSim 是行为仿真；Quartus 对同地址读写的映射、行为及新版实板结果不能由 Vivado 的 BRAM 报告推出。

输入契约：有效像素必须在合法光栅范围内，列号须小于 `MAX_W`。该模块不为任意越界坐标提供独立保护；串口入口和直接流入口的尺寸职责不同。畸形帧被标记后，已进入流水线的像素不会被追溯撤销。
