# FPGA Sobel 图像边缘检测加速器

[English](README.md) · [架构与复现](docs/reproduce.md) · [验证证据](docs/validation.md)

**当前时序状态：**公开版完整 UART 系统已完成干净编译，但慢速角下尚未满足 50 MHz setup 时序，最差裕量 **−8.327 ns**。详见[本次构建报告](docs/validation.md)，不能将早期核心时序通过写成完整系统时序收敛。

基于 **Cyclone IV EP4CE6E22C8、50 MHz 时钟**的 Verilog 图像处理项目。Python/OpenCV 将 640×480 灰度图通过 UART 发给 FPGA，硬件完成 3×3 Sobel 运算后回传 638×478 边缘图，共 **304,964 个有效像素**。

![已有板级结果：输入、FPGA 输出、Python 参考](docs/results/comparison.png)

## 已完成的工作

- 像素流坐标管理、SOF/EOL 同步与错误恢复、两行缓存、3×3 窗口和 Sobel 流水线。
- `|Gx| + |Gy|` 梯度幅值近似，超过 255 时饱和，去掉输入外围一圈。
- UART 帧解析、4 字节回传 FIFO、Python 双向收发与逐像素参考比较。
- UART 默认速率从 115200 提升到 **2 Mbps**，主机取消每 128 字节等待 20 ms 的旧限速策略。
- 此前板级测试报告单帧耗时由 **62.63 s 降为 2.06 s，约 30.4 倍**。这是端到端耗时改善，不代表 Sobel 算术核心提速 30 倍。
- 本次对四组已有 FPGA 输出重新离线验证：从各自原图重新计算参考结果，每张图 304,964 个像素，错误像素数和最大绝对误差均为 0。

2.06 s 来自此前用户板级测试记录，本次整理没有重新连接板卡计时；多图零误差由仓库内实际输出与本次离线复核日志支持，不等同于本次重新采集四帧。

## 复现入口

```powershell
python -m pip install -r requirements.txt
python python/verify_saved_results.py
```

板级复现：使用 **Quartus II 13.1** 打开 `pixel_position.qpf`，编译并下载；确认 USB-UART 支持 2 Mbps，修改 `python/send_receive_sobel.py` 的 `PORT` 后运行：

```powershell
python python/send_receive_sobel.py
```

当前脚本使用 `images/test3.jpg`，结果写入 `output/sobel_fpga3.png` 和 `output/sobel_reference3.png`。每次独立测试前复位。其他图片需同时调整输入路径和两个输出名，避免覆盖已有结果。完整接线、协议、ModelSim 仿真和构建说明见[复现文档](docs/reproduce.md)。

## 工程边界

当前完成固定 640×480 的单张图像 UART 板级链路；尚未完成实时视频、摄像头/HDMI、板级连续多帧和运行时动态分辨率。核心模块支持编译时分辨率参数。旧版核心资源统计与时序数据不能直接代表当前完整 UART 系统。

公开构建配置使用实际顶层与相对路径，关闭 SignalTap；本机 SignalTap 配置、波形、会话、缓存和临时串口实验保留在本地。原有 Git 历史保留，其中早期记录仅代表对应阶段。
