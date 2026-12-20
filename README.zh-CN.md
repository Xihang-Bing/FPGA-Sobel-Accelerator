# FPGA Sobel 图像边缘检测加速器

[English](README.md) · [架构与复现](docs/reproduce.md) · [验证记录](docs/validation.md)

共用的 Verilog Sobel 像素流核心面向两套工程：已有实板记录的 **Cyclone IV EP4CE6E22C8 UART 版**，以及只验证内部数据通路的 **Zynq-7020 版**。运行时尺寸支持 **宽 3–640、高 3–480 像素**。输出只包含 3×3 窗口完整的内部区域，尺寸为 `(W−2) × (H−2)`。

## Zynq-7020：BRAM 行缓存与 Sobel 流水线

Vivado 2026.2 将按行奇偶交替写入的两行同步缓存映射为两个 RAMB18。Sobel 在求出有符号梯度后增加一级寄存，坐标和 valid 同步对齐。原工程的 `sobel_stream_top` 布线后满足 **5 ns（200 MHz）内部时钟约束**，**WNS +0.596 ns**，无 setup 违例。这不是实板运行频率；外部 I/O 时序未完整约束，摄像头、HDMI、VDMA 和 DDR3 尚未实现。

[Vivado 重建与验证](docs/vivado_build.md) · [BRAM 优化](docs/bram_optimization.md) · [时序与资源](docs/timing_optimization.md)

![此前固定 640×480 版本的实板输出](docs/results/comparison.png)

## Cyclone IV UART：协议与数据通路

`A5 5A | width_hi width_lo | height_hi height_lo | W×H 个灰度字节`

宽和高各为 16 位无符号大端整数。解析器将宽高、像素有效信号和 SOF/EOL 交给像素流模块。两行缓存构成 3×3 窗口，梯度幅值按 `min(abs(Gx) + abs(Gy), 255)` 计算，经 4 字节 FIFO 回传。回包没有帧头，主机按 `(W−2) × (H−2)` 个字节接收。新版 6 字节帧头与旧版只有 2 字节帧头的收发协议不兼容。

## 运行和验证

要复现已有实板记录，请使用 [`4fb9284`](https://github.com/Xihang-Bing/FPGA-Sobel-Accelerator/tree/4fb9284) 的 RTL。用 Quartus II 13.1 打开 `pixel_position.qpf`，顶层为 `sobel_uart_system_top`。连接支持 2 Mbps 的 TTL 串口适配器，交叉接 TX/RX 并共地，接线前核对板卡电平。

```powershell
python -m pip install -r requirements.txt
python python/send_receive_sobel.py --port COM3 --size 17 13
python python/send_receive_sobel.py --port COM3 --test
vsim -c -do simulation/run.do
```

将 `COM3` 换成实际端口。脚本把输入、FPGA 输出、参考图和差分图保存到 `output/`。`--test` 依次发送多种尺寸，最后一帧左右翻转，便于发现前一帧数据残留。

## 验证结果与边界

- **ModelSim-Altera 10.1d：**全量回归 **11 个 Testbench 全过**，其中 UART 帧解析 14 项、像素流 11 项、Sobel 流水线顶层 12 项；另有 UART 接收至解析器的联测，核对了 6 字节帧头和 48 个像素。
- **作者实板验证：**无需重烧切换分辨率、跨帧残留检查、与 OpenCV 逐像素对比均已通过。这些记录早于本轮 BRAM 和流水线优化；新版未重新上板。
- **旧版固定尺寸证据：**4 组已有输出各含 304,964 个有效像素，离线复核均为零误差；用 `python python/verify_saved_results.py` 可复核。62.63 s → 2.06 s 是旧版单帧端到端耗时，不是新版重测或算术核心提速。
- **时序：**旧公开版在 50 MHz、慢速 85°C 角下的最差 setup 裕量为 −8.327 ns；Zynq 的时序结论不能用于 Cyclone IV。上述测试不等于已验证连续满速串口、摄像头/HDMI 或实时视频。

更多细节见[复现文档](docs/reproduce.md)和[验证记录](docs/validation.md)。
