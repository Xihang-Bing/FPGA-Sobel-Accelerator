> 历史阶段归档：本文保留当时的配置与结果，不代表当前完整 UART 系统。当前说明见 [validation.md](validation.md) 和仓库 README。

# FPGA Sobel over UART：真实图像端到端验证

## 已验证的版本

本记录固化当前已经通过真实图像板级验证的实现，不包含 B6 吞吐优化。

链路：Python 灰度图 → UART RX → 帧解析 → Sobel 流水线 → 4 字节 FIFO → UART TX → Python 参考结果比较。

- FPGA 系统时钟：50 MHz；UART：115200 baud，8N1。
- 帧格式：`A5 5A` + 640×480 个 8 位灰度像素，共 307202 字节。
- 发送方式：每次 128 字节，`flush()` 后等待 20 ms；最后一块可以不足 128 字节。
- 输入：640×480；去除外围一圈后的输出：638×478。
- 板级验证结果（用户提供）：接收 304964 字节，全部匹配 Python Sobel 参考值，错误像素 0，最大绝对误差 0。
- 算法：3×3 Sobel，`abs(Gx) + abs(Gy)`，饱和截断到 255。
- 满速发送仍会丢包，待 B6 优化；当前结果仅适用于上述分块限速条件。

## 复现入口

`python/send_receive_sobel.py` 为端到端验证入口，依赖 `opencv-python`、`numpy`、`pyserial`。当前脚本固定使用 COM3；复现前确认串口及板卡接线。

保留的输入图像为 `images/test.jpg`，脚本以灰度读取并缩放到 640×480。脚本先开启接收线程，再分块发送，收满后重建图像并与参考值逐像素比较。接收长度不符时只保存残缺数据，不重建图像。

从项目根目录运行：

```text
python python/send_receive_sobel.py
```

`python/send_uart_image.py` 是早期的单向满速发送入口，不代表已验证的无丢包工作方式。

板级工程入口为 `pixel_position.qpf`，当前 `pixel_position.qsf` 顶层为 `sobel_uart_system_top`。保留现有引脚与 SignalTap 设置及其引用的 `stp2.stp`；`db/stp2_auto_stripped.stp` 属于 Quartus 生成内容，随构建生成，不入库。已有调试节点可能包含先前顶层的层级名称，本次不调整配置或功能代码。

新增仿真覆盖 UART RX、UART TX、帧解析、UART 图像输入和 Sobel 回传桥接。已有 ModelSim `.mpf` 的本机会话修改未纳入本次提交。

## 提交前离线复核

2026-12-03 对现有 `output/sobel_fpga.png` 和 `output/sobel_reference.png` 解码后比较：尺寸均为 638×478，304964 个像素全部一致，错误像素 0，最大绝对误差 0。Python 脚本语法检查通过。

本次整理未重新进行板级串口传输，也未重新进行 RTL 仿真或 Quartus 编译。本地 `python/.venv` 缺少 `cv2`，因此没有从输入原图重新计算参考结果；离线复核比较的是两张已有输出图像。

SHA-256：

| 文件 | SHA-256 |
|---|---|
| `images/test.jpg` | `51d8b35195137e1c34f94e4e88c9349c23e493cf77a4768afb5ea32e232cec6b` |
| `output/sobel_fpga.png` | `da21ca59acf94767a86c09853ebc499434f8108be7c7dfbfe2d5a1c95fe9e5fd` |
| `output/sobel_reference.png` | `da21ca59acf94767a86c09853ebc499434f8108be7c7dfbfe2d5a1c95fe9e5fd` |

`output/` 中的图像和残缺接收数据仅保留在本机，不提交。Quartus/ModelSim 缓存、波形、备份和虚拟环境继续由 `.gitignore` 排除。
