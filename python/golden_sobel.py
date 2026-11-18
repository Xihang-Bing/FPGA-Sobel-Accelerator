import numpy as np
import cv2

frame0 = np.full((6, 8), 100, dtype=np.uint8)

rng = np.random.default_rng(2026)

frame1 = rng.integers(
    0,
    256,
    size=(6, 8),
    dtype=np.uint8
)

def sobel_golden(group):
    group_cal = group.astype(np.int32)
    results = []

    for y in range(1, 5):
        for x in range(1, 7):
            slice_group = group_cal[y - 1:y + 2, x - 1:x + 2]

            p00 = slice_group[0, 0]
            p01 = slice_group[0, 1]
            p02 = slice_group[0, 2]

            p10 = slice_group[1, 0]
            p11 = slice_group[1, 1]
            p12 = slice_group[1, 2]

            p20 = slice_group[2, 0]
            p21 = slice_group[2, 1]
            p22 = slice_group[2, 2]

            Gx = (p02 + 2 * p12 + p22) - (p00 + 2 * p10 + p20)
            Gy = (p20 + 2 * p21 + p22) - (p00 + 2 * p01 + p02)

            G = abs(Gx) + abs(Gy)

            if G > 255:
                sobel = 255
            else:
                sobel = G
            results.append((x, y, Gx, Gy, sobel))

    return results

result0 = sobel_golden(frame0)
result1 = sobel_golden(frame1)

input0 = frame0.flatten()
input1 = frame1.flatten()

input_all = np.concatenate([input0, input1])

print(len(input_all))

gx0_cv = cv2.Sobel(frame0, cv2.CV_16S, 1, 0, ksize=3)
gy0_cv = cv2.Sobel(frame0, cv2.CV_16S, 0, 1, ksize=3)

gx1_cv = cv2.Sobel(frame1, cv2.CV_16S, 1, 0, ksize=3)
gy1_cv = cv2.Sobel(frame1, cv2.CV_16S, 0, 1, ksize=3)

error0 = False

result0_list = []
result1_list = []

for x, y, Gx, Gy, sobel in result0:
    result0_list.append(sobel)
    if gx0_cv[y, x]!= Gx or gy0_cv[y, x] != Gy:
        error0 = True

if not error0:
    print("frame0 check passed")

error1 = False

for x, y, Gx, Gy, sobel in result1:
    result1_list.append(sobel)
    if gx1_cv[y, x] != Gx or gy1_cv[y, x] != Gy:
        error1 = True

if not error1:
    print("frame1 check passed")

expected_x_all = np.array(
    [item[0] for item in result0 + result1],
    dtype=np.uint8
)

expected_y_all = np.array(
    [item[1] for item in result0 + result1],
    dtype=np.uint8
)

print(len(expected_x_all))
print(len(expected_y_all))

print(expected_x_all[:6])
print(expected_y_all[:6])

print(expected_x_all[24:30])
print(expected_y_all[24:30])

expected_all = np.concatenate([result0_list, result1_list])
expected_all = expected_all.astype(np.uint8)

print(len(expected_all))

from pathlib import Path

vector_dir = Path(__file__).resolve().parent.parent / "vectors"
vector_dir.mkdir(exist_ok=True)

np.savetxt(vector_dir / "input.hex", input_all, fmt="%02X")
np.savetxt(vector_dir / "expected_sobel.hex", expected_all, fmt="%02X")
np.savetxt(vector_dir / "expected_x.hex", expected_x_all, fmt="%X")
np.savetxt(vector_dir / "expected_y.hex", expected_y_all, fmt="%X")

for file in vector_dir.glob("*.hex"):
    lines = file.read_text().splitlines()
    print(file.name, "数量:", len(lines))
    print("前5项:", lines[:5])