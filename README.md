# FPGA Sobel Accelerator

[中文说明](README.zh-CN.md) · [Architecture & reproduction](docs/reproduce.md) · [Validation evidence](docs/validation.md)

**Timing status:** the clean public UART-system build completes, but fails 50 MHz setup timing at slow corners (worst slack **−8.327 ns**). This is a known open issue; see the [actual build reports](docs/validation.md).

A Verilog Sobel image-processing pipeline on **Cyclone IV EP4CE6E22C8**, connected to a Python/OpenCV host through full-duplex UART. The board accepts a 640 × 480 grayscale image and returns 638 × 478 edge pixels. This is a validated single-image hardware project, not a real-time video system.

![Four actual image results: input, FPGA output, reference](docs/results/comparison.png)

## Results

| Item | Result / scope |
|---|---|
| FPGA clock | 50 MHz |
| UART | 2,000,000 baud, 8N1 |
| Input / output | 307,200 / 304,964 pixels, 8-bit grayscale |
| Algorithm | 3 × 3 Sobel, `min(abs(Gx) + abs(Gy), 255)`, valid interior only |
| Reported board round trip | 2.06 s per single frame; previous throttled version: 62.63 s |
| Observed improvement | Approximately 30.4× end-to-end; not a compute-kernel speedup |
| Offline evidence | Four saved FPGA outputs match freshly computed references, zero mismatches per image |

The 2.06 s and 62.63 s timings were reported during earlier board testing. They were not measured again during repository preparation. The offline comparison is reproducible from committed fixtures and output images; see [evidence and limitations](docs/validation.md).

## System

```mermaid
flowchart LR
    PC[Python: grayscale + resize] -->|A5 5A + 307200 bytes| RX[UART RX]
    RX --> Parser[Frame parser: pixel / valid / SOF / EOL]
    Parser --> Stream[Pixel stream + coordinates]
    Stream --> Lines[Two line buffers + 3x3 window]
    Lines --> Sobel[Sobel gradients + 8-bit saturation]
    Sobel --> FIFO[4-byte return FIFO]
    FIFO --> TX[UART TX]
    TX -->|304964 raw bytes| Host[Python reconstruction + reference comparison]
```

The active top is `sobel_uart_system_top`. The streaming core can accept a pixel per clock after pipeline filling, but the demonstrated system throughput is limited by serial transport. There is no downstream backpressure, CRC or response frame header.

## Quick start

Install Python with OpenCV, NumPy and pyserial, then run from the repository root:

```powershell
python -m pip install -r requirements.txt
python python/verify_saved_results.py
```

For a board run, build `pixel_position.qpf` in **Quartus II 13.1**, program the FPGA and set `PORT` in `python/send_receive_sobel.py` to your adapter. The script currently uses `images/test3.jpg`, 2 Mbps, and saves `output/sobel_fpga3.png` and `output/sobel_reference3.png`. To test another fixture, change `IMAGE_PATH` and both output names together. Reset before each independently tested image; do not infer continuous multi-frame support.

```powershell
python python/send_receive_sobel.py
```

Use a compatible TTL USB-UART adapter, cross TX/RX and connect ground. Check the board's I/O voltage before connection. Pin assignments and exact build/simulation steps are in [reproduction](docs/reproduce.md).

## Repository

| Directory | Contents |
|---|---|
| `rtl/` | Streaming core, UART, frame parser, return bridge, board top |
| `simulation/` | Module testbenches and portable ModelSim batch entry |
| `python/` | Host board test, golden model, saved-result verifier |
| `vectors/` | Historical 8 × 6 multi-pattern regression fixtures |
| `images/` | Four input fixtures, inspected for EXIF/GPS metadata |
| `docs/results/` | Existing actual board outputs, references and offline recheck record |

## Scope

Validated board configuration: fixed 640 × 480, single-image UART processing. Resolution parameters in the core are compile-time parameters. Runtime resolution changes, continuous multi-frame board operation, camera input, HDMI and real-time video have not been completed. Historical core-only timing/resource results do not describe the current UART system. See [validation](docs/validation.md) for current simulation coverage and known legacy issues.
