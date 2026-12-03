import cv2
import numpy as np
import serial

img = cv2.imread("images/test.jpg", cv2.IMREAD_GRAYSCALE)
if img is None:
    raise FileNotFoundError("图片读取失败！")
else:
    print("图片读取成功！")

img = cv2.resize(img, (640, 480))

print(img.shape)
print(img.dtype)

pixel_bytes = img.tobytes()

header = bytes([0xA5, 0x5A])
packet = header + pixel_bytes

print("数据总长度：", len(packet))
print("前10个字节：", packet[:10].hex(" "))

with serial.Serial("COM3", 115200, timeout=5) as ser:
    sent = ser.write(packet)
    ser.flush()
    print(f"已提交发送 {sent} 字节")