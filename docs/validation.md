# Validation evidence / 验证记录

## 2026-12-18 dynamic-resolution regression

ModelSim-Altera 10.1d completed `vsim -c -do simulation/run.do` with exit code 0 and all 11 testbenches passing, including a repeat from a fresh simulation library. The RTL is the board-tested dynamic snapshot (`ebd5bae`); the compatibility fix updates tests and the runner, not RTL.

- UART parser: 14/14 cases, including invalid dimensions and timeout recovery. UART RX-to-parser: 54 received bytes, 48 pixels, one SOF, six EOLs and one frame-done pulse.
- Pixel stream: 11/11 cases, including malformed EOL. Sobel stream top: 12/12 cases, 1,008,455 valid outputs in total. Line buffer and standalone Sobel pipeline each produced 304,964 valid results for a 640×480 input.
- Pixel position, Sobel core, UART RX, UART TX and return bridge also passed. The existing unused `sync_locked` warning remains. The inactive legacy UART debug top is not part of the build or regression.

The project author reported passing board checks for changes of size without reprogramming, stale-frame data and agreement with OpenCV. No new board or timing run was done during this regression refresh. A full-frame return-UART stress test was not part of this batch. Results below are historical and apply to their stated revisions.

## 2026-12-05 offline result check

No board was connected or reprogrammed during this check. Four pre-existing FPGA output images were decoded and compared against newly recomputed OpenCV Sobel results from each corresponding input (grayscale resize to 640×480, L1 magnitude, saturation, valid interior). All four saved reference images also match the corresponding FPGA output.

| Fixture | Output pixels | Mismatches | Maximum absolute error |
|---|---:|---:|---:|
| test.jpg | 304964 | 0 | 0 |
| test1.jpg | 304964 | 0 | 0 |
| test2.jpg | 304964 | 0 | 0 |
| test3.jpg | 304964 | 0 | 0 |

Reproduce with `python python/verify_saved_results.py`. Machine-readable results, source/capture SHA-256 values and dependency versions are in [offline_validation.json](results/offline_validation.json). Original inputs have no EXIF tags (including GPS); published PNGs contain decoded image pixels without optional source metadata. The comparison montage uses existing captures, not generated or simulated board output.

## Board performance record

Prior user board testing reported 640×480 input, 638×478 output, 304964 received bytes, 2 Mbps UART and 2.06 s single-frame elapsed time. The original throttled version used 115200 baud and 128-byte writes with 20 ms waits, with a reported 62.63 s elapsed time. Ratio: `62.63 / 2.06 = 30.40`. These are prior reported measurements; raw timing console logs are not included in the repository. The saved images support pixel correctness, not the timing measurement itself. No repeated-trial statistics are available.

The optimization changes existing UART defaults and removes deliberate host waits. It does not modify the Sobel algorithm, add a large FIFO or establish sustained video throughput. At 2 Mbps 8N1, the raw upper bound is 200000 payload bytes/s in each direction; a 307202-byte request alone takes at least about 1.536 s on the wire. TX/RX overlap, so simply adding both directions' wire times is not the observed full-duplex lower bound. The 2.06 s result includes host and adapter overhead and is about 0.49 single frames/s, not real-time video.

## 2026-12-05 ModelSim-Altera recheck

ModelSim-Altera 10.1d (bundled with Quartus II 13.1) compiled the active sources and ran the ten testbenches below. [Sanitized actual console record](results/modelsim_validation.txt).

| Test | Observed result |
|---|---|
| pixel_position | 640×480, error_count=0 |
| pixel_stream | 640×480, error_count=0 |
| line_buffer_3x3 | 304964 valid windows, errors=0 |
| sobel_core | error_count=0 |
| sobel_pipeline | 304964 valid outputs, errors=0 |
| sobel_stream_top | 307200 inputs, 304964 outputs, errors=0 |
| uart_rx | Observed A5, 00, FF, 96 at current 2 Mbps default; observational bench |
| uart_tx | 3 bytes, error_count=0 at 2 Mbps |
| uart_frame_parser | 96 pixels, 2 SOFs, 12 EOLs, error_count=0; small-frame module test |
| sobel_uart_bridge | error_count=0 |

Two old coordinate testbenches used 4/3-bit coordinates despite 640×480 dimensions; only their testbench widths were corrected to 10/9 bits. RX stimulus bit time and TX test baud were aligned with the existing 2 Mbps RTL defaults. No algorithm or state-machine changes were made. The batch entry fails on nonzero available error counters; the RX bench prints observed bytes and is not a comprehensive self-checking UART stress test.

Known warnings include an unused `sync_locked` output connection and a missing `frame_done` connection in a small parser test. Legacy `uart_image_input_top.v` contains a trailing port-list comma rejected by this simulator; that unused module and `tb_uart_image_input` are excluded without altering RTL. The active board top does not instantiate it. There is no current integrated full-frame UART testbench or continuous multi-frame board proof.

## Historical results

Original history is retained. [stream.md](stream.md) describes the earlier core-only stage and its reported eight-pattern regression, RAM inference, 548 logic cells, 24 RAM segments and positive 50 MHz internal slack. Those figures are historical, not measurements of the current UART top. [uart_validation.md](uart_validation.md) records the old 115200-baud throttled board version. New README and this record define the current scope. The current SDC is a 50 MHz clock constraint, with incomplete external I/O delay constraints.

## 2026-12-05 clean public-tree Quartus build

Built an exported copy of the staged public repository with Quartus II 13.1, SignalTap disabled, using `quartus_sh --flow compile pixel_position`. Analysis/synthesis, fitter, assembler and TimeQuest completed; overall compilation reported **0 errors and 18 warnings**. A successful tool flow does not imply timing closure.

The complete `sobel_uart_system_top` uses **939 / 6272 logic elements (15%)**, **416 registers**, **15360 / 276480 memory bits (6%)**, and no embedded multipliers or PLLs. These measurements apply to the public configuration, not the local SignalTap-enabled build.

| Timing corner | Setup slack (ns) | Hold slack (ns) |
|---|---:|---:|
| Slow 1200mV 85°C | **-8.327** | +0.452 |
| Slow 1200mV 0°C | **-5.880** | +0.401 |
| Fast 1200mV 0°C | +7.992 | +0.167 |

**The current complete UART system does not close timing at the 50 MHz target.** External I/O is also incompletely constrained. Earlier positive core-only timing results and prior successful board images do not establish complete-system timing closure. No functional RTL repair was attempted during repository preparation. Board behavior reported earlier remains evidence for that tested setup, not a guarantee across device/process/voltage/temperature corners. Rebuilding this public configuration and programming it has not been revalidated on hardware.

Actual reports: [fitter summary](results/pixel_position.fit_summary.txt), [timing summary](results/pixel_position.sta_summary.txt), [build console with local paths removed](results/quartus_build.txt). Existing warnings include width truncation, unused signals and incomplete timing constraints; consult the full record before extending the design.
