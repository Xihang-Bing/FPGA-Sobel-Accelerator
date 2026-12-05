> 历史阶段归档：本文保留当时的配置与结果，不代表当前完整 UART 系统。当前说明见 [validation.md](validation.md) 和仓库 README。

# FPGA 实时 Sobel 图像处理数据通路设计与验证

## 1. 项目目标

本项目实现基于 FPGA 的实时灰度图像 Sobel 边缘检测数据通路。

当前已经完成：

- 同步灰度像素流接口；
- SOF / EOL 帧行同步协议；
- 像素坐标生成；
- 3×3 Line Buffer；
- Sobel Gx / Gy 梯度计算；
- `|Gx| + |Gy|` 梯度幅值近似；
- 8 bit 饱和输出；
- 数据与坐标流水对齐；
- 异常帧检测与 SOF 重新同步；
- 图像尺寸参数化；
- 640×480 完整数据流仿真；
- Cyclone IV EP4CE6E22C8 综合与布局布线；
- 50 MHz 时序验证。

当前 RTL 数据通路为：

`pixel_in / pixel_valid / SOF / EOL → pixel_stream → line_buffer_3x3 → sobel_core → sobel_out / valid_out / x_out / y_out`

---

# 2. 当前图像配置

## 2.1 参数化配置

当前设计不再固定为早期验证阶段使用的 8×6 图像，而通过参数控制图像尺寸和坐标位宽。

顶层目标配置为：

```verilog
parameter W      = 640;
parameter H      = 480;
parameter X_BITS = 10;
parameter Y_BITS = 9;
```

| 参数 | 当前值 | 说明 |
|---|---:|---|
| W | 640 | 图像宽度 |
| H | 480 | 图像高度 |
| X_BITS | 10 | 横坐标位宽 |
| Y_BITS | 9 | 纵坐标位宽 |
| 像素位宽 | 8 bit | 灰度像素 |
| 灰度范围 | 0～255 | 黑到白 |

坐标位宽需要满足：

`2^X_BITS >= W`

`2^Y_BITS >= H`

当前配置中：

`2^10 = 1024 >= 640`

`2^9 = 512 >= 480`

因此当前有效输入坐标范围为：

- x：0～639
- y：0～479

---

## 2.2 扫描顺序

图像采用逐行扫描（Row-major）方式输入，即从左到右完成一行，再从上到下进入下一行。

第一行：

`(0,0) → (1,0) → ... → (639,0)`

随后进入第二行：

`(0,1) → (1,1) → ... → (639,1)`

最终一个输入像素为：

`(639,479)`

一帧输入像素总数为：

`N_in = W × H = 640 × 480 = 307200`

像素序号与二维坐标之间满足：

`x = index % W`

`y = index / W`

其中 `/` 为整数除法。

---

# 3. 输入像素流接口

输入采用同步像素流接口。

| 信号 | 位宽 | 说明 |
|---|---:|---|
| clk | 1 bit | 系统时钟 |
| rst_n | 1 bit | 低电平有效异步复位 |
| pixel_in | 8 bit | 输入灰度像素 |
| pixel_valid | 1 bit | 当前输入像素有效 |
| SOF | 1 bit | 帧首标志 |
| EOL | 1 bit | 行尾标志 |

所有输入信号均在 `posedge clk` 被采样。

Testbench 通常在 `negedge clk` 改变输入信号，以避免与 DUT 在同一仿真时刻发生竞争。

---

# 4. pixel_valid 协议

只有当 `pixel_valid=1` 时，当前像素才会被系统接收。

当 `pixel_valid=0` 时：

- 当前 `pixel_in` 不参与处理；
- 像素坐标不推进；
- Line Buffer 不更新；
- 3×3 窗口不推进；
- 不产生新的有效 Sobel 输出；
- `valid_out=0`；
- 已寄存的数据和坐标保持原值。

当前设计不包含 `ready` 信号，因此没有下游反压机制。

输入端可以通过 `pixel_valid=0` 插入空拍，但 FPGA 必须能够处理连续 `pixel_valid=1` 的像素流。

---

# 5. SOF / EOL 帧行同步协议

## 5.1 SOF

`SOF` 表示 Start of Frame。

当：

- `pixel_valid=1`
- `SOF=1`
- `EOL=0`

时，当前像素被定义为新一帧的第一个像素：

`(x,y) = (0,0)`

随后内部下一像素位置更新为：

`(1,0)`

合法 SOF 同时具有重新同步功能，可以清除上一帧异常造成的同步状态。

---

## 5.2 EOL

`EOL` 表示 End of Line。

对于宽度为 W 的图像，正常情况下：

`EOL=1`

必须与：

`x=W-1`

同时出现。

当前 640×480 配置下，`EOL=1` 应当只出现在 `x=639` 的像素上。

---

## 5.3 坐标推进

普通像素满足 `x<W-1` 时：

`x_next = x + 1`

`y_next = y`

行尾满足 `x=W-1` 且 `EOL=1` 时：

`x_next = 0`

若 `y<H-1`：

`y_next = y + 1`

若已经位于最后一行：

`y_next = 0`

因此最后一个像素 `(639,479)` 正常结束后，内部下一坐标回到 `(0,0)`。

---

# 6. 协议错误检测

系统对 EOL 与当前横坐标是否匹配进行检查。

正常条件为：

`EOL == (x == W-1)`

如果：

`EOL != (x == W-1)`

则置位：

`frame_error = 1`

典型异常包括：

### EOL 提前

当前 `x<W-1`，却收到 `EOL=1`。

### EOL 缺失

当前已经 `x=W-1`，却收到 `EOL=0`。

进入错误状态后：

- `frame_error` 保持为 1；
- 普通像素不能使系统自动恢复；
- 坐标停止正常推进；
- Line Buffer 不接收错误状态下的像素；
- 必须等待新的合法 SOF。

---

# 7. SOF 错误恢复

新的合法 SOF 具有重新同步作用。

当 `frame_error=1` 时，如果收到：

- `pixel_valid=1`
- `SOF=1`
- `EOL=0`

则：

- 当前像素坐标重新定义为 `(0,0)`；
- 下一像素坐标更新为 `(1,0)`；
- `frame_error=0`。

早期 RTL 曾存在一个非阻塞赋值相关问题：

```verilog
frame_error <= EOL;

if (!frame_error) begin
    ...
end
```

由于 `frame_error` 在当前时钟过程结束后才更新，上述判断读取的是旧值。

修正后不再根据旧 `frame_error` 判断当前 SOF 是否有效，而直接根据当前 `EOL` 判断 SOF 是否合法。

因此合法的 `SOF=1、EOL=0` 可以立即重新同步。

---

# 8. pixel_stream 输出

`pixel_stream` 输出：

| 信号 | 说明 |
|---|---|
| pixel_out | 当前接受的有效像素 |
| x_out | 当前像素横坐标 |
| y_out | 当前像素纵坐标 |
| valid_out | 当前输出是否有效 |
| frame_error | 当前帧协议错误状态 |

SOF 对应像素固定输出 `(0,0)`。

当 `pixel_valid=0` 时：

- `valid_out=0`；
- 像素与坐标寄存器保持上一有效值。

---

# 9. 3×3 Line Buffer

## 9.1 基本结构

Sobel 算法需要当前像素周围的 3×3 邻域。

窗口定义为：

|  |  |  |
|---|---|---|
| p00 | p01 | p02 |
| p10 | p11 | p12 |
| p20 | p21 | p22 |

当前输入像素位于窗口右下角 `p22`。

由于输入采用逐行扫描，只需要保存前两行像素，即可与当前行形成完整 3×3 窗口。

当前结构采用两级 Line Buffer 与三行横向移位寄存器组合实现。

---

## 9.2 Line Buffer 深度

当前目标图像宽度为：

`W = 640`

因此每条行缓存深度为：

`640 × 8 bit`

两行原始图像数据理论存储量为：

`2 × 640 × 8 = 10240 bit`

当前 RTL 中 Line Buffer 使用参数化数组：

```verilog
reg [7:0] line_buffer_1 [0:W-1];
reg [7:0] line_buffer_2 [0:W-1];
```

综合时 Quartus 已成功将相关存储结构推断为片上 RAM。

---

# 10. 3×3 窗口有效条件

设当前输入像素坐标为 `(x,y)`。

只有满足：

`pixel_valid && !frame_error && x>=2 && y>=2`

时，才能形成完整 3×3 窗口。

此时：

`window_valid = 1`

否则：

`window_valid = 0`

---

# 11. 窗口中心坐标

当前输入像素 `(x,y)` 是窗口右下角，因此窗口中心坐标为：

`center_x = x - 1`

`center_y = y - 1`

窗口覆盖区域为：

|  |  |  |
|---|---|---|
| (x-2,y-2) | (x-1,y-2) | (x,y-2) |
| (x-2,y-1) | (x-1,y-1) | (x,y-1) |
| (x-2,y) | (x-1,y) | (x,y) |

中心位置为 `(x-1,y-1)`。

---

# 12. 边缘处理策略

当前设计不进行：

- 零填充；
- 镜像填充；
- 边缘复制。

只处理能够形成完整 3×3 邻域的内部像素。

因此有效 Sobel 坐标范围为：

`1 <= x_out <= W-2`

`1 <= y_out <= H-2`

对于 640×480：

- x_out：1～638
- y_out：1～478

有效输出尺寸为：

`638 × 478`

有效输出数量为：

`N_out = (W-2) × (H-2) = 638 × 478 = 304964`

外围一圈像素不产生有效 Sobel 输出。

---

# 13. Sobel 梯度计算

## 13.1 Gx

当前水平梯度计算为：

`Gx = (p02 + 2×p12 + p22) - (p00 + 2×p10 + p20)`

对应权值：

| -1 | 0 | +1 |
|---:|---:|---:|
| -2 | 0 | +2 |
| -1 | 0 | +1 |

实现中拆分为：

`Gx_pos = p02 + 2×p12 + p22`

`Gx_neg = p00 + 2×p10 + p20`

`Gx = Gx_pos - Gx_neg`

单侧最大值为：

`255 + 2×255 + 255 = 1020`

因此：

- Gx_pos / Gx_neg：10 bit unsigned
- Gx：11 bit signed

Gx 范围为：

`-1020 ～ +1020`

---

## 13.2 Gy

当前垂直梯度计算为：

`Gy = (p20 + 2×p21 + p22) - (p00 + 2×p01 + p02)`

对应权值：

| -1 | -2 | -1 |
|---:|---:|---:|
| 0 | 0 | 0 |
| +1 | +2 | +1 |

实现中：

`Gy_pos = p20 + 2×p21 + p22`

`Gy_neg = p00 + 2×p01 + p02`

`Gy = Gy_pos - Gy_neg`

Gy 范围同样为：

`-1020 ～ +1020`

因此使用 11 bit signed 表示。

---

# 14. 梯度幅值近似

为避免平方、乘法和平方根运算，当前硬件不计算欧氏距离形式的：

`sqrt(Gx² + Gy²)`

而采用：

`G = |Gx| + |Gy|`

作为梯度强度近似。

最大理论值为：

`1020 + 1020 = 2040`

因此 G 使用 11 bit unsigned 表示。

---

# 15. 8 bit 饱和输出

最终 Sobel 输出为 8 bit。

若 `G<=255`：

`sobel_out = G`

若 `G>255`：

`sobel_out = 255`

即：

`sobel_out = min(G,255)`

采用饱和而不是直接截取低 8 bit，可以防止强边缘发生数值回绕。

---

# 16. Sobel 流水时序

`line_buffer_3x3` 和 `sobel_core` 都在 `posedge clk` 更新寄存器。

Line Buffer 在某个时钟沿产生：

- `p00～p22`
- `center_x`
- `center_y`
- `window_valid`

由于使用非阻塞赋值 `<=`，Sobel Core 在同一个时钟沿看到的仍然是 Line Buffer 上一周期的输出。

因此整体关系为：

`有效输入像素 → Line Buffer 形成窗口 → 延迟 1 个时钟周期 → Sobel Core 输出结果`

流水线填充完成后，可以达到每个时钟周期处理一个输入像素，并在内部有效区域连续产生 Sobel 输出。

---

# 17. 输出数据与坐标对齐

当 `window_valid=1` 时，Sobel Core 同时寄存：

- `sobel_out`
- `x_out`
- `y_out`
- `valid_out`

因此 `sobel_out` 始终与 `(x_out,y_out)` 表示同一个原始图像中心像素位置。

当 `valid_out=0` 时：

- `sobel_out` 保持上一有效结果；
- `x_out`、`y_out` 保持上一有效坐标；
- 下游必须以 `valid_out` 判断当前输出是否有效。

---

# 18. B1：早期固定尺寸验证

项目早期使用：

- W = 8
- H = 6
- X_BITS = 3
- Y_BITS = 3

进行基础功能验证。

输入像素总数：

`8 × 6 = 48`

有效输出：

`(8-2) × (6-2) = 6 × 4 = 24`

B1 阶段完成了：

- 逐行像素输入；
- SOF 帧首同步；
- EOL 行尾检测；
- `pixel_valid` 空拍；
- 3×3 窗口生成；
- Sobel Gx/Gy；
- 8 bit 饱和；
- 输出坐标对齐；
- EOL 协议错误检测；
- `frame_error` 锁定；
- SOF 错误恢复；
- 错误帧后重新完成完整 Sobel 输出。

8×6 配置仅作为早期功能验证使用，不再代表当前目标图像尺寸。

---

# 19. B2：Python Golden Model 与多模式回归

为独立验证 RTL 的 Sobel 数值，建立 Python / OpenCV Golden Model。

Golden Model 与 RTL 使用相同的：

`Gx → Gy → |Gx| + |Gy| → 255 饱和`

测试图案包括：

- 常量图像；
- 垂直阶跃；
- 水平阶跃；
- 对角结构；
- 固定随机图像；
- 反向垂直阶跃；
- 反向水平阶跃；
- 棋盘图案。

Python 生成：

- `input.hex`
- `expected_sobel.hex`
- `expected_x.hex`
- `expected_y.hex`

用于 RTL 自动回归。

8 帧回归结果：

- input count = 384
- valid count = 192
- error count = 0

说明硬件输出与独立 Golden Model 一致。

---

# 20. B4：分辨率参数化

原固定 8×6、3 bit x、3 bit y 的设计已经改为参数化设计。

涉及参数化的主要模块包括：

- `pixel_position`
- `pixel_stream`
- `line_buffer_3x3`
- `sobel_core`
- `sobel_pipeline`
- `sobel_stream_top`

参数由 `sobel_stream_top` 向下逐级传递。

当前目标配置：

- W = 640
- H = 480
- X_BITS = 10
- Y_BITS = 9

---

# 21. 参数化模块验证

## 21.1 pixel_position

采用非默认 10×7 配置验证固定常数是否已经清除。

结果：

`error_count = 0`

---

## 21.2 pixel_stream

采用 10×7 配置验证 SOF / EOL、坐标和像素输出。

结果：

`error_count = 0`

---

## 21.3 line_buffer_3x3

直接采用目标尺寸 640×480。

输入测试图案：

`pixel(x,y) = (x+y) mod 256`

完整测试一帧。

结果：

- error count = 0
- valid count = 304964

与理论值：

`638 × 478 = 304964`

一致。

---

## 21.4 sobel_core

将坐标接口改为：

- X_BITS = 10
- Y_BITS = 9

使用大坐标验证不存在原 3 bit 坐标截断问题，同时继续测试：

- 全常量窗口；
- Gx > 0；
- Gx < 0；
- Gy > 0；
- Gy < 0；
- 255 饱和；
- `window_valid=0` 输出保持。

结果：

`error_count = 0`

---

## 21.5 sobel_pipeline

采用 640×480 完整验证：

`Line Buffer → Sobel Core`

输入测试图案：

`pixel(x,y) = (x+y) mod 256`

Testbench 独立计算期望 Sobel 值。

结果：

- input pixels = 307200
- valid count = 304964
- error count = 0

---

## 21.6 sobel_stream_top

最终对完整数据链进行 640×480 验证：

`SOF / EOL → pixel_stream → 坐标 → line_buffer_3x3 → sobel_core → sobel_out`

仿真结果：

- count = 307205
- input count = 307200
- valid count = 304964
- error count = 0
- frame_error = 0

因此完整 640×480 数据流功能验证通过。

---

# 22. Quartus 综合配置

目标 FPGA：

- Cyclone IV
- EP4CE6E22C8

当前综合顶层：

`sobel_stream_top`

当前主要参数：

- W = 640
- H = 480
- X_BITS = 10
- Y_BITS = 9

---

# 23. Line Buffer RAM 推断

Quartus Analysis & Synthesis 成功识别 Line Buffer 中的存储结构，并推断出 `altsyncram`。

RAM 参数包括：

- WIDTH_A = 8
- WIDTHAD_A = 10
- NUMWORDS_A = 640
- WIDTH_B = 8
- WIDTHAD_B = 10
- NUMWORDS_B = 640

当前访问结构最终推断出 3 个 RAM 相关实例，用于满足当前行缓存访问方式。

因此 640 像素宽 Line Buffer 没有简单地被实现为大量离散寄存器，而是成功使用 FPGA 片上存储资源。

---

# 24. 综合资源结果

当前综合结果：

| 项目 | 结果 |
|---|---:|
| Logic cells | 548 |
| RAM segments | 24 |

当前 Sobel 核心数据通路在 EP4CE6E22C8 上能够完成综合与布局布线。

当前资源统计只对应现阶段的：

`像素流 + Line Buffer + Sobel`

尚未加入：

- 实际图像输入接口；
- HDMI 显示时序；
- HDMI 输出；
- 图像叠加；
- 中值滤波；
- 形态学处理。

因此最终板级系统资源占用会继续增加。

---

# 25. 时钟约束

开发板 FPGA 主时钟目标为 50 MHz，对应时钟周期为 20 ns。

当前 SDC：

```tcl
create_clock -name clk -period 20.000 [get_ports {clk}]
derive_clock_uncertainty
```

第一行建立 50 MHz 时钟约束。

`derive_clock_uncertainty` 用于让 TimeQuest 根据器件和时钟模型加入时钟不确定度估计。

---

# 26. 50 MHz 时序验证

在 20 ns 时钟约束下，TimeQuest 对多个工艺角进行了分析。

| 工艺角 | Worst Setup Slack | Worst Hold Slack |
|---|---:|---:|
| Slow 1200mV 85°C | +6.444 ns | +0.431 ns |
| Slow 1200mV 0°C | +7.509 ns | +0.401 ns |
| Fast 1200mV 0°C | +14.024 ns | +0.154 ns |

所有已分析内部寄存器路径均满足：

- setup slack > 0
- hold slack > 0

因此当前 640×480 Sobel 核心数据通路满足 50 MHz 内部时序要求。

---

# 27. 当前仍存在的综合警告

## 27.1 Line Buffer 位宽截断警告

当前仍存在类似：

`truncated value with size 32 to match size of target (10)`

`truncated value with size 32 to match size of target (9)`

的警告。

主要来源于 `x_in - 1`、`y_in - 1` 一类表达式中 Verilog 整数字面量默认位宽与目标坐标位宽不同。

当前功能仿真和综合结果均正确，因此暂未作为阻塞问题处理。

---

## 27.2 未分配物理引脚

当前顶层逻辑接口仍包含：

- `pixel_in`
- `pixel_valid`
- `SOF`
- `EOL`
- `sobel_out`
- `valid_out`
- `x_out`
- `y_out`

这些信号尚未映射到最终板级物理接口，因此 Quartus 会报告：

`No exact pin location assignment`

该问题需要在实际输入接口与 HDMI 输出接口确定后处理。

---

## 27.3 外部 I/O 时序尚未完整约束

当前 SDC 已建立系统时钟约束，但尚未加入 `set_input_delay`、`set_output_delay` 等外部接口时序约束。

因此当前已经验证的是 FPGA 内部数据通路的 50 MHz 时序。

待 CH32V203 ↔ FPGA、HDMI 等实际板级接口确定后，再根据真实接口时序增加 I/O 约束。

---

# 28. 当前阶段结论

当前已经完成从早期 8×6 功能原型到 640×480 参数化 Sobel 数据通路的迁移。

完整功能仿真结果：

| 项目 | 结果 |
|---|---:|
| 输入像素数量 | 307200 |
| 有效 Sobel 输出 | 304964 |
| 数据或坐标错误 | 0 |
| frame_error | 0 |

Quartus 综合：PASS

Fitter：PASS

Line Buffer 片上 RAM 推断：PASS

50 MHz 内部时序：PASS

至此，B4 分辨率参数化与 Sobel 核心硬件适配阶段完成。

---

# 29. 后续主线

## B5 实际图像输入

- 确认 CH32V203 ↔ FPGA 数据接口；
- 建立实际像素数据传输；
- 将实际输入转换为 `pixel_in / pixel_valid / SOF / EOL`。

## B6 HDMI 显示

- 建立视频时序；
- 生成行场同步；
- 对齐 Sobel 输出坐标与显示坐标；
- HDMI 输出边缘图像。

## B7 完整板级系统

实现：

`实际图像输入 → FPGA 实时 Sobel → HDMI 实时显示`

并验证：

- 帧率；
- 总延迟；
- 资源占用；
- 实时性。

## B8 算法扩展

在完整系统稳定后继续加入：

- 中值滤波；
- 形态学处理；
- 原图 / 边缘图叠加；
- 资源与实时性评估。

当前后续工作的重点已经从 Sobel 数学计算本身，转向真实像素来源、板级数据接口和视频显示链路。