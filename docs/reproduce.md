# Architecture and reproduction / 架构与复现

## Active hardware

`sobel_uart_system_top` connects `uart_rx` → `uart_frame_parser` → `sobel_stream_top` (`pixel_stream` → `line_buffer_3x3` → `sobel_core`) → `sobel_uart_bridge` → `uart_tx`.

Input is `A5 5A`, two big-endian bytes for width, two for height, then exactly W×H row-major grayscale bytes. Width is 3–640 and height is 3–480. There is no checksum or flow-control handshake. The parser generates SOF/EOL; the core preserves valid/data/coordinate alignment and emits only complete windows. The return bridge is a four-entry byte FIFO with an overflow indication. The response has no header: exactly (W−2)×(H−2) raw bytes are expected. Both UART defaults are 2,000,000 baud at 50 MHz (25 clocks per bit), 8N1.

`Gx=(p02+2*p12+p22)-(p00+2*p10+p20)` and `Gy=(p20+2*p21+p22)-(p00+2*p01+p02)`; output is `min(abs(Gx)+abs(Gy),255)`. The output corresponds to input center coordinates x=1…W−2, y=1…H−2. Two maximum-width line buffers and horizontal registers form the window; no full-frame buffer is required in the core.

## Board build

1. Install Quartus II 13.1 with Cyclone IV support; open `pixel_position.qpf` from a fresh checkout.
2. Confirm device EP4CE6E22C8 and top `sobel_uart_system_top`. Public QSF lists active sources using relative paths and disables SignalTap. Local debug captures are not required.
3. Compile in Quartus, or run `quartus_sh --flow compile pixel_position` from the root. Review fitter pin and timing reports, including unconstrained I/O, before programming.
The earlier fixed-size public build had negative setup slack at slow corners; see [validation](validation.md). The dynamic version has no new timing result. Do not treat successful compilation as timing closure.

4. Program `output_files/pixel_position.sof` with your board's programmer. Reset with `rst_n` active low.

| Signal | QSF pin | Connection |
|---|---|---|
| clk | PIN_25 | Board 50 MHz oscillator |
| rst_n | PIN_91 | Active-low reset |
| uart_rxd | PIN_75 | Adapter TX |
| uart_txd | PIN_76 | Adapter RX |
| overflow | PIN_77 | Debug indication |

Pins are board-specific. The inherited QSF default I/O setting is 2.5 V; verify actual board bank supply and adapter levels. Share ground and use TTL UART rather than RS-232 voltage levels. SDC sets a 20 ns clock; external I/O delay constraints are incomplete. Do not present clock-constrained internal timing as complete board timing closure.

## Host test

Install `requirements.txt`. The preparation environment used OpenCV 5.1.0 and NumPy 2.4.6 for offline checks; other versions are not certified by this record. Use `python python/send_receive_sobel.py --port COM3 --size 17 13` for one selected size, or `--port COM3 --test` for sequential size changes. Use your actual port and leave `BAUD_RATE=2000000`. The host starts its receiver before sending the complete packet, flushes the serial writer, and waits for the remaining output. A short response is saved as `output/<frame-tag>_partial.bin` instead of being reshaped.

The elapsed value covers send/receive/host overhead, excluding later image saves and reference calculation. Check byte count, error count and maximum error in the console; a received image alone is insufficient. The script prints a warning for mismatched pixels, so do not use its exit code alone as a correctness check. The `--test` sequence changes dimensions without a reset between frames; it is not a sustained full-rate transport test.

`send_uart_image.py` is an earlier one-way host script, not the current validation entry.

## Offline result check

From the root, `python python/verify_saved_results.py` recomputes Sobel from each `images/test*.jpg` and compares it with `docs/results/sobel_fpga*.png`. It exits nonzero on a pixel or shape mismatch. It needs no board. The result JSON records original capture file hashes before metadata-free PNG export; exported PNG file hashes may differ while decoded pixels remain identical.

## ModelSim-Altera

From the root, run `vsim -c -do simulation/run.do`. The script compiles Verilog into ignored `simulation/build/`, then runs the selected existing module testbenches. It uses relative paths; no `.mpf` or generated NativeLink script is needed. All 11 testbenches check an error counter, including the UART RX-to-parser bench. The legacy `uart_image_input_top.v` is not in the active board hierarchy and is excluded; its old interface and syntax are retained unchanged. The independently wired `tb_uart_image_input` is included. See [validation](validation.md) for the results.

The historical Python eight-pattern golden model writes relative to its current directory: run it inside `python/` using `python golden_sobel.py`. Those vectors are 8×6 historical regression data; current 640×480 pipeline benches compute expected values internally. The active batch tests do not claim to rerun the historical eight-frame regression.
