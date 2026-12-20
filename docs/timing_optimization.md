# Sobel 流水线与时序 / Sobel pipeline and timing

## 流水线分级

`sobel_core` 先计算带符号的 Gx、Gy，将两者连同坐标和 valid 寄存一拍；后一级取绝对值、求和、饱和到 8 位并输出。正负单边加权和最大为 1,020（10 位），有符号差值为 −1,020 至 +1,020（11 位），幅值相加的保守上界为 2,040（11 位）。算法与饱和截断不变。

The registered RAM read and the gradient register add two cycles relative to the former shared datapath; neither introduces backpressure. A valid window/result can follow its predecessor on the next clock when input geometry permits. This is pipeline throughput, not measured frame rate.

## 作者工程的布局布线记录

Vivado 2026.2，`xc7z020clg400-2`，顶层 `sobel_stream_top`，`sys_clk` 周期 5.000 ns。优化前数据来自作者保留的对比结果；优化后数值与原工程 Routed 时序报告核对。

| Routed timing | Before gradient register | After gradient register |
|---|---:|---:|
| WNS (ns) | −1.218 | +0.596 |
| TNS (ns) | −9.019 | 0.000 |
| Setup failing endpoints | 8 | 0 |
| WHS (ns) | +0.105 | +0.072 |
| THS (ns) | 0.000 | 0.000 |

优化前违例路径从窗口寄存器 `p00_reg[3]` 到 `sobel_out_reg`，数据路径延迟 6.155 ns。该值是报告中的数据路径延迟，不是直接用来反推 WNS 的时钟周期差。

| Final implementation hierarchy | LUT | FF | RAMB18 | DSP |
|---|---:|---:|---:|---:|
| sobel_stream_top | 236 | 239 | 2 | 0 |
| sobel_pipeline | 126 | 190 | 2 | 0 |
| line_buffer_3x3 | 95 | 120 | 2 | 0 |
| sobel_core | 31 | 70 | 0 | 0 |
| pixel_stream | 110 | 49 | 0 | 0 |

层级值包含子模块，不能跨层相加。原工程综合顶层是 238 LUT、239 FF、2 RAMB18、0 DSP，不是上表的实现统计。原工程默认利用率文件生成于布局阶段，顶层总数与作者的 Routed 层级记录一致；不同实现运行的细节可变。

原 Routed 时序报告列出 44 个输入没有 input delay、29 个输出没有 output delay，并报告 0 个未约束的内部端点。+0.596 ns 仅限该时钟约束下分析的内部路径；并未证明外部 I/O 时序，也未在 BX71 板上实测 200 MHz。

使用[工程重建脚本](vivado_build.md)从空工程重建已复现表中优化后的时序和层级占用。Vivado 综合日志也确认两个 640 × 8 bank 均为单端口 READ_FIRST。
