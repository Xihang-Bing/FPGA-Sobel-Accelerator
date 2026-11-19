import numpy as np
import cv2

constant = np.full((6, 8), 100, dtype=np.uint8)

rng = np.random.default_rng(2026)
random_img = rng.integers(
    0,
    256,
    size=(6, 8),
    dtype=np.uint8
)

vertical_step = np.zeros((6, 8), dtype=np.uint8)
vertical_step[:, 4:] = 255

horizontal_step = np.zeros((6, 8), dtype=np.uint8)
horizontal_step[3:, :] = 255

diagonal = np.zeros((6, 8), dtype=np.uint8)
for y in range(6):
    diagonal[y, 3 + y:] = 255

reverse_vertical_step = np.zeros((6, 8), dtype=np.uint8)
reverse_vertical_step[:, :4] = 255

reverse_horizontal_step = np.zeros((6, 8), dtype=np.uint8)
reverse_horizontal_step[:3, :] = 255

checkerboard = np.zeros((6, 8), dtype=np.uint8)
for y in range(6):
    for x in range(8):
        if y % 2 == 0:
            if x % 2 == 1:
                checkerboard[y, x] = 255
        else:
            if x % 2 == 0:
                checkerboard[y, x] = 255

frames = [
    constant,
    vertical_step,
    horizontal_step,
    diagonal,
    random_img,
    reverse_vertical_step,
    reverse_horizontal_step,
    checkerboard
]

frame_names = [
    "constant",
    "vertical_step",
    "horizontal_step",
    "diagonal",
    "random",
    "reverse_vertical_step",
    "reverse_horizontal_step",
    "checkerboard"
]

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

all_results = []

for frame in frames:
    result = sobel_golden(frame)
    all_results.append(result)

print(len(frames))
print(len(all_results))

for result in all_results:
    print(len(result))



error = False

for frame_name, frame, result in zip(frame_names, frames, all_results):
    gx_cv = cv2.Sobel(frame, cv2.CV_16S, 1, 0, ksize=3)
    gy_cv = cv2.Sobel(frame, cv2.CV_16S, 0, 1, ksize=3)

    for x, y, Gx, Gy, sobel in result:
        sobel_cv = min(
            abs(int(gx_cv[y, x])) + abs(int(gy_cv[y, x])),
            255
        )
        if (Gx != gx_cv[y, x]
                or Gy != gy_cv[y, x]
                or sobel != sobel_cv):
            print(frame_name, x, y, "error")
            error = True

if not error:
    print("All OK")

input_all = []
for frame in frames:
    input = frame.flatten()
    input_all.append(input)

input_all = np.concatenate(input_all)

print(input_all.shape)
print(len(input_all))

expected_sobel_all = []
for result in all_results:
    for x, y, Gx, Gy, sobel in result:
        expected_sobel_all.append(sobel)

expected_sobel_all = np.array(expected_sobel_all, dtype=np.uint8)

expected_x_all = []
expected_y_all = []

for result in all_results:
    for x, y, Gx, Gy, sobel in result:
        expected_x_all.append(x)
        expected_y_all.append(y)

from pathlib import Path
vector_dir = Path("../vectors")
np.savetxt(
    vector_dir / "input.hex",
    input_all,
    fmt="%02X"
)
np.savetxt(
    vector_dir / "expected_sobel.hex",
    expected_sobel_all,
    fmt="%02X"
)
np.savetxt(
    vector_dir / "expected_x.hex",
    expected_x_all,
    fmt="%X"
)

np.savetxt(
    vector_dir / "expected_y.hex",
    expected_y_all,
    fmt="%X"
)