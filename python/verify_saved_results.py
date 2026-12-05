"""Recheck saved board outputs without opening a serial port."""
from pathlib import Path
import cv2
import numpy as np

root = Path(__file__).resolve().parent.parent
failed = False
for suffix in ("", "1", "2", "3"):
    source = root / "images" / f"test{suffix}.jpg"
    actual = cv2.imread(str(root / "docs/results" / f"sobel_fpga{suffix}.png"), 0)
    image = cv2.imread(str(source), 0)
    if image is None or actual is None:
        raise SystemExit(f"Missing or unreadable fixture: {source.name}")
    image = cv2.resize(image, (640, 480))
    gx = cv2.Sobel(image, cv2.CV_16S, 1, 0, ksize=3).astype(np.int32)
    gy = cv2.Sobel(image, cv2.CV_16S, 0, 1, ksize=3).astype(np.int32)
    expected = np.clip(np.abs(gx) + np.abs(gy), 0, 255).astype(np.uint8)[1:-1, 1:-1]
    if actual.shape != expected.shape:
        raise SystemExit(f"Shape mismatch: {source.name}: {actual.shape}")
    difference = np.abs(actual.astype(np.int16) - expected.astype(np.int16))
    count = int(np.count_nonzero(difference))
    maximum = int(difference.max())
    print(f"{source.name}: pixels={actual.size}, mismatches={count}, max_error={maximum}")
    failed |= count != 0
raise SystemExit(1 if failed else 0)
