from pathlib import Path
import threading
import time
import struct
import argparse

import cv2
import numpy as np
import serial


# ==================== 参数 ====================

ROOT = Path(__file__).resolve().parent.parent
IMAGE_PATH = ROOT / "images" / "test3.jpg"
OUTPUT_DIR = ROOT / "output"

PORT = "COM3"
BAUD_RATE = 2_000_000

MAX_W = 640
MAX_H = 480

RX_TIMEOUT = 10

OUTPUT_DIR.mkdir(exist_ok=True)


# ==================== 图像尺寸处理 ====================

def prepare_image(img, size=None):
    h, w = img.shape

    if size is None:
        scale = min(1.0, MAX_W / w, MAX_H / h)

        width = round(w * scale)
        height = round(h * scale)
    else:
        width, height = size

    if not (3 <= width <= MAX_W and 3 <= height <= MAX_H):
        raise ValueError(
            f"非法图像尺寸：{width}x{height}"
        )

    if width != w or height != h:
        img = cv2.resize(
            img,
            (width, height),
            interpolation=cv2.INTER_AREA
        )

    return img


# ==================== 构建通信数据包 ====================

def build_packet(img):
    h, w = img.shape

    header = struct.pack(
        ">2sHH",
        b"\xA5\x5A",
        w,
        h
    )

    return header + img.tobytes()


# ==================== Sobel 黄金模型 ====================

def sobel_reference(img):

    gx = cv2.Sobel(
        img, cv2.CV_16S, 1, 0, ksize=3
    )

    gy = cv2.Sobel(
        img, cv2.CV_16S, 0, 1, ksize=3
    )

    magnitude = (
        np.abs(gx.astype(np.int32))
        + np.abs(gy.astype(np.int32))
    )

    reference = np.clip(
        magnitude, 0, 255
    ).astype(np.uint8)

    return reference[1:-1, 1:-1]


# ==================== 串口双向收发 ====================

def exchange(ser, packet, expected_bytes, received):

    stop_event = threading.Event()
    receive_errors = []

    def receive_uart():
        try:
            while (
                not stop_event.is_set()
                and len(received) < expected_bytes
            ):
                remaining = expected_bytes - len(received)

                chunk = ser.read(min(4096, remaining))

                if chunk:
                    received.extend(chunk)

        except Exception as exc:
            receive_errors.append(exc)

    receiver = threading.Thread(
        target=receive_uart
    )

    start_time = time.monotonic()

    receiver.start()

    try:
        sent = ser.write(packet)

        if sent != len(packet):
            raise IOError(
                f"发送不完整：{sent}/{len(packet)}"
            )

        ser.flush()

        receiver.join(timeout=RX_TIMEOUT)

        timed_out = receiver.is_alive()

    finally:
        stop_event.set()
        receiver.join()

    elapsed = time.monotonic() - start_time

    if receive_errors:
        raise RuntimeError(
            f"串口接收异常：{receive_errors[0]}"
        )

    if timed_out or len(received) != expected_bytes:
        raise TimeoutError(
            f"接收超时：{len(received)}/{expected_bytes}"
        )

    # 检查是否存在额外输出
    extra = ser.read(1)

    if extra:
        received.extend(extra)
        received.extend(ser.read(ser.in_waiting))

        raise IOError(
            f"检测到额外输出：{len(received)} 字节"
        )

    return elapsed


# ==================== 单帧发送与验证 ====================

def run_frame(ser, img, tag):

    h, w = img.shape

    expected_bytes = (w - 2) * (h - 2)

    packet = build_packet(img)

    print("\n========== 发送信息 ==========")
    print("输入尺寸：", img.shape)
    print("输出尺寸：", (h - 2, w - 2))
    print("帧头：", packet[:6].hex(" ").upper())
    print("待发送字节：", len(packet))
    print("预计接收字节：", expected_bytes)

    received = bytearray()

    try:
        elapsed = exchange(
            ser,
            packet,
            expected_bytes,
            received
        )

    except Exception:
        raw_path = OUTPUT_DIR / f"{tag}_partial.bin"
        raw_path.write_bytes(received)

        print("实际接收：", len(received))
        print("已保存原始接收数据：", raw_path)

        raise

    print("实际接收：", len(received), "字节")
    print(f"收发耗时：{elapsed:.3f} 秒")

    # 重建 FPGA 图像
    fpga_image = np.frombuffer(
        bytes(received),
        dtype=np.uint8
    ).reshape(h - 2, w - 2)

    # 计算 Python 参考图像
    reference = sobel_reference(img)

    # 逐像素比较
    difference = cv2.absdiff(
        fpga_image,
        reference
    )

    error_mask = fpga_image != reference

    error_pixels = int(
        np.count_nonzero(error_mask)
    )

    # 保存图像
    input_path = OUTPUT_DIR / f"{tag}_input.png"
    output_path = OUTPUT_DIR / f"{tag}_fpga.png"
    reference_path = OUTPUT_DIR / f"{tag}_reference.png"
    difference_path = OUTPUT_DIR / f"{tag}_diff.png"

    for path, image in [
        (input_path, img),
        (output_path, fpga_image),
        (reference_path, reference),
        (difference_path, difference)
    ]:
        success, data = cv2.imencode(".png", image)

        if not success:
            raise IOError(f"图片保存失败：{path}")

        path.write_bytes(data.tobytes())

    print("\n========== 验证结果 ==========")
    print("FPGA 图像尺寸：", fpga_image.shape)
    print("参考图像尺寸：", reference.shape)
    print("错误像素数：", error_pixels)
    print("最大绝对误差：", int(difference.max()))
    print("FPGA 图像已保存：", output_path)

    if error_pixels == 0:
        print("PASS：FPGA 与 Python Sobel 结果完全一致")

    else:
        y, x = np.argwhere(error_mask)[0]

        print("FAIL：FPGA 与 Python 结果存在差异")

        print(
            f"首个错误位置：x={x}, y={y}, "
            f"FPGA={fpga_image[y, x]}, "
            f"参考={reference[y, x]}"
        )

        raise ValueError("逐像素验证失败")


# ==================== 主程序 ====================

def main():

    parser = argparse.ArgumentParser()

    parser.add_argument(
        "image",
        nargs="?",
        type=Path,
        default=IMAGE_PATH
    )

    parser.add_argument(
        "--port",
        default=PORT
    )

    group = parser.add_mutually_exclusive_group()

    group.add_argument(
        "--size",
        nargs=2,
        type=int,
        metavar=("W", "H")
    )

    group.add_argument(
        "--test",
        action="store_true"
    )

    args = parser.parse_args()

    # 读取图片
    raw = args.image.read_bytes()

    if not raw:
        raise ValueError("图片文件为空")

    img = cv2.imdecode(
        np.frombuffer(raw, dtype=np.uint8),
        cv2.IMREAD_GRAYSCALE
    )

    if img is None:
        raise FileNotFoundError(
            f"图片读取失败：{args.image}"
        )

    print("图片读取成功")
    print("原图尺寸：", img.shape)

    # 多分辨率测试模式
    if args.test:

        sizes = [
            (8, 6),
            (3, 3),
            (17, 13),
            (640, 480),
            (320, 240),
            (640, 480)
        ]

    elif args.size:

        sizes = [tuple(args.size)]

    else:

        sizes = [None]

    frames = [
        prepare_image(img, size)
        for size in sizes
    ]

    # 最后一帧水平翻转，检查跨帧污染
    if args.test:
        frames[-1] = np.ascontiguousarray(
            frames[-1][:, ::-1]
        )

    print("\n打开串口：", args.port)
    print("波特率：", BAUD_RATE)

    with serial.Serial(
        port=args.port,
        baudrate=BAUD_RATE,
        bytesize=serial.EIGHTBITS,
        parity=serial.PARITY_NONE,
        stopbits=serial.STOPBITS_ONE,
        timeout=0.05,
        write_timeout=10
    ) as ser:

        ser.reset_input_buffer()

        for index, frame in enumerate(frames, 1):

            h, w = frame.shape

            tag = (
                f"sobel_{args.image.stem}_"
                f"{index:02d}_{w}x{h}"
            )

            print("\n================================")
            print(f"第 {index}/{len(frames)} 帧")
            print("================================")

            run_frame(ser, frame, tag)

    print("\n================================")
    print(f"全部 {len(frames)} 帧验证通过！")
    print("================================")


if __name__ == "__main__":
    try:
        main()

    except (OSError, ValueError, RuntimeError, cv2.error) as exc:
        raise SystemExit(f"测试停止：{exc}")