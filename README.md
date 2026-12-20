# FPGA Sobel Accelerator

[中文说明](README.zh-CN.md) · [Architecture and reproduction](docs/reproduce.md) · [Validation evidence](docs/validation.md)

A shared Verilog Sobel stream core with two integration targets: a historical **Cyclone IV EP4CE6E22C8** UART build and a **Zynq-7020** internal datapath build. Both use runtime image dimensions: **3–640 pixels wide and 3–480 pixels high**. The output contains the valid image interior, `(W−2) × (H−2)`.

## Zynq-7020: BRAM and pipelined Sobel

Vivado 2026.2 maps the two synchronous, row-parity line buffers to two RAMB18s. The Sobel core registers the signed gradients before absolute value and saturation, with coordinates and valid aligned. The original routed `sobel_stream_top` met the **5 ns (200 MHz) internal clock constraint** with **+0.596 ns WNS** and zero setup violations. This is not a board-tested clock rate; external I/O timing, camera, HDMI, VDMA and DDR3 are outside this revision.

[Vivado build and verification](docs/vivado_build.md) · [BRAM optimization](docs/bram_optimization.md) · [Timing and resources](docs/timing_optimization.md)

![Saved board results from the earlier 640 × 480 version](docs/results/comparison.png)

## Cyclone IV UART: protocol and architecture

`A5 5A | width_hi width_lo | height_hi height_lo | W×H grayscale bytes`

Dimensions are unsigned 16-bit big-endian values. The parser supplies the dimensions, pixel-valid, SOF and EOL to the streaming datapath. Two line buffers feed the 3 × 3 Sobel window; output is `min(abs(Gx) + abs(Gy), 255)`. A four-byte FIFO feeds the return UART. The response has no header; the host expects exactly `(W−2) × (H−2)` bytes. The new six-byte header is not compatible with the old two-byte-only host/bitstream protocol.

## Run and verify

For the historical board-tested RTL, use the source at [`4fb9284`](https://github.com/Xihang-Bing/FPGA-Sobel-Accelerator/tree/4fb9284). Open `pixel_position.qpf` in Quartus II 13.1; the active top is `sobel_uart_system_top`. Use a compatible 2 Mbps TTL UART adapter, cross TX/RX and share ground. Verify board I/O levels before connecting.

```powershell
python -m pip install -r requirements.txt
python python/send_receive_sobel.py --port COM3 --size 17 13
python python/send_receive_sobel.py --port COM3 --test
vsim -c -do simulation/run.do
```

Replace `COM3` with your adapter's port. The host writes input, FPGA, reference and difference images to `output/`. The `--test` mode sends several sizes sequentially and flips the final input to expose stale data from the previous frame.

## Validation and limits

- **ModelSim-Altera 10.1d:** all **11 testbenches** passed. This includes 14 parser cases, 11 pixel-stream cases, 12 Sobel-stream cases, and a UART RX-to-parser test that checked a 6-byte header and 48 pixels.
- **Board testing, reported by the project author:** size changes without reprogramming, cross-frame checks and pixel-by-pixel comparison against OpenCV passed. This evidence predates the BRAM/pipeline changes; no new board run was performed.
- **Earlier fixed-size evidence:** four saved 640 × 480 board inputs produced 304,964 valid output pixels each, with zero mismatches on offline recheck. The reported 62.63 s → 2.06 s improvement was end-to-end for the earlier build, not a new timing measurement or a kernel speedup. Recheck with `python python/verify_saved_results.py`.
- **Timing:** the earlier public 50 MHz build had −8.327 ns worst setup slack at the slow 85 °C corner. The Zynq timing result does not carry over to Cyclone IV. The tests do not establish sustained live video, camera/HDMI operation or continuous full-rate UART throughput.

See the [reproduction guide](docs/reproduce.md) and [validation record](docs/validation.md) for details.
