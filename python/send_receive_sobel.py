
from pathlib import Path
import threading
import time

import cv2
import numpy as np
import serial

# ==================== 参数 ====================

ROOT = Path(__file__).resolve().parent.parent
IMAGE_PATH = ROOT / "images" / "test.jpg"
OUTPUT_DIR = ROOT / "output"

PORT = "COM3"
BAUD_RATE = 115200

W = 640
H = 480

EXPECTED_BYTES = (W - 2) * (H - 2)

OUTPUT_DIR.mkdir(exist_ok=True)

# ==================== 读取原图 ====================

img = cv2.imread(str(IMAGE_PATH), cv2.IMREAD_GRAYSCALE)

if img is None:
    raise FileNotFoundError(f"图片读取失败：{IMAGE_PATH}")

img = cv2.resize(img, (W, H))

# 帧头 + 全部灰度像素
packet = bytes([0xA5, 0x5A]) + img.tobytes()

print("图片读取成功")
print("原图尺寸：", img.shape)
print("待发送字节：", len(packet))
print("预计接收字节：", EXPECTED_BYTES)

# ==================== 接收线程 ====================

received = bytearray()
receive_errors = []


def receive_uart(ser):
    try:
        while len(received) < EXPECTED_BYTES:
            remaining = EXPECTED_BYTES - len(received)
            chunk = ser.read(min(4096, remaining))

            if chunk:
                received.extend(chunk)

    except Exception as exc:
        receive_errors.append(exc)


# ==================== 双向串口通信 ====================

print("\n打开串口：", PORT)

with serial.Serial(
    port=PORT,
    baudrate=BAUD_RATE,
    bytesize=serial.EIGHTBITS,
    parity=serial.PARITY_NONE,
    stopbits=serial.STOPBITS_ONE,
    timeout=0.1
) as ser:

    # 清除可能残留的旧接收数据
    ser.reset_input_buffer()

    # 先启动接收线程，避免漏掉 FPGA 的早期输出
    receiver = threading.Thread(
        target=receive_uart,
        args=(ser,),
        daemon=True
    )

    receiver.start()

    print("开始发送图片，同时接收 FPGA 结果...")
    start_time = time.monotonic()

    sent = 0
    CHUNK_SIZE = 128

    print("限速发送模式：128 字节 / 20 ms")
    send_start = time.monotonic()

    for i in range(0, len(packet), CHUNK_SIZE):
        chunk = packet[i:i + CHUNK_SIZE]
        sent += ser.write(chunk)
        ser.flush()
        time.sleep(0.02)

    print(f"发送阶段耗时：{time.monotonic() - send_start:.2f} 秒")

    # 等待 FPGA 发送最后剩余的数据
    receiver.join(timeout=10)

    elapsed = time.monotonic() - start_time

    print("实际接收：", len(received), "字节")
    print(f"总耗时：{elapsed:.2f} 秒")

    if receiver.is_alive():
        print("接收等待超时")

    if receive_errors:
        raise RuntimeError(f"串口接收异常：{receive_errors[0]}")

# ==================== 检查接收数据 ====================

if len(received) != EXPECTED_BYTES:
    raw_path = OUTPUT_DIR / "sobel_rx_partial.bin"
    raw_path.write_bytes(received)

    print("\n接收字节数不符合预期！")
    print("已保存原始接收数据：", raw_path)
    print("本次不重建图像，避免产生错误的像素排列。")
    raise SystemExit(1)

# 还原为 478×638 灰度图
fpga_image = np.frombuffer(
    bytes(received), dtype=np.uint8
).reshape(H - 2, W - 2)

output_path = OUTPUT_DIR / "sobel_fpga.png"

cv2.imwrite(str(output_path), fpga_image)

print("\nFPGA Sobel 图像已保存：", output_path)

# ==================== Python Sobel 参考结果 ====================

gx = cv2.Sobel(img, cv2.CV_16S, 1, 0, ksize=3)
gy = cv2.Sobel(img, cv2.CV_16S, 0, 1, ksize=3)

# 与 FPGA 的 |Gx| + |Gy|、255 截断方式一致
magnitude = np.abs(gx.astype(np.int32)) + np.abs(
    gy.astype(np.int32)
)

reference = np.clip(magnitude, 0, 255).astype(np.uint8)

# FPGA 不输出图像外围一圈像素
reference = reference[1:-1, 1:-1]

reference_path = OUTPUT_DIR / "sobel_reference.png"
cv2.imwrite(str(reference_path), reference)

# ==================== 逐像素比较 ====================

difference = np.abs(
    fpga_image.astype(np.int16)
    - reference.astype(np.int16)
)

error_mask = fpga_image != reference
error_pixels = int(np.count_nonzero(error_mask))

print("\n========== 验证结果 ==========")
print("FPGA 图像尺寸：", fpga_image.shape)
print("参考图像尺寸：", reference.shape)
print("错误像素数：", error_pixels)
print("最大绝对误差：", int(difference.max()))

if error_pixels == 0:
    print("PASS：FPGA 与 Python Sobel 结果完全一致")
else:
    print("WARNING：FPGA 与 Python 结果存在差异")
    y, x = np.argwhere(error_mask)[0]
    print(
        f"首个错误位置：x={x}, y={y}, "
        f"FPGA={fpga_image[y, x]}, "
        f"参考={reference[y, x]}"
    )
