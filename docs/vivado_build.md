# Vivado 工程重建 / Rebuild the Vivado project

## Target

- Vivado 2026.2; Zynq-7020 part `xc7z020clg400-2` (the part on BX71).
- Implementation top: `sobel_stream_top`. It uses six shared Verilog files from `rtl/`, not a copied RTL tree or block design.
- `vivado/sobel_timing.xdc` defines only the 5 ns clock on `clk`. No board pin, I/O standard, or external delay assignments are provided. Run routing for internal analysis, not bitstream generation or programming.

## Commands

Run from the repository root with Vivado on PATH. Each command needs a new output directory. Under Windows use a short project path if the tools report path-length problems.

```powershell
vivado -mode batch -source vivado/build.tcl -tclargs build/vivado-project project
vivado -mode batch -source vivado/build.tcl -tclargs build/vivado-sim sim
vivado -mode batch -source vivado/build.tcl -tclargs build/vivado-route route
vsim -c -do simulation/run.do
```

`project` creates an editable project; `sim` runs `tb_sobel_stream_top` in XSim and checks its error count; `route` runs synthesis and implementation through route_design, then writes route status, timing (including unconstrained paths), and hierarchical utilization reports to the output directory. It checks worst setup/hold slack for constrained paths and does not program the board. Vivado may also generate a journal and log in the launch directory.

## Validation

- XSim 2026.2: 12/12 stream-top cases, 1,017,311 input pixels, 1,008,455 outputs, zero errors. Cases cover runtime dimensions, minimum size, several input patterns, and idle cycles.
- ModelSim-Altera 10.1d: all 11 repository testbenches passed. The RAM bench checks window timing and all nine pixel taps (304,964 valid windows); the core checks positive/negative gradients, saturation, coordinate/valid alignment and an invalid cycle; the pipeline checks the final output count after draining.
- Fresh Vivado project from the Tcl script: both 640 × 8 banks inferred as single-port Read First RAMB18; routing completed and reproduced +0.596 ns setup and +0.072 ns hold slack with no constrained setup/hold failures.
- Quartus II 13.1: a clean, isolated compile of `sobel_uart_system_top` with the committed Cyclone IV project settings completed synthesis, fitting, and TimeQuest (0 errors, 16 warnings). TimeQuest reported incomplete constraints; this compile is neither a complete timing sign-off nor a board regression.
- See [timing](timing_optimization.md) and [BRAM](bram_optimization.md) for report stages and limits. The historical Cyclone IV UART board evidence predates the new shared RTL. No complete board regression was run for this revision.

后续工作：BX71 实板验证、I/O 约束、摄像头采集与 SCCB/DVP、跨时钟域、AXI VDMA、DDR3 帧缓存、HDMI 实时输出。以上尚未实现或验证；本工程不把仿真吞吐量写成实测帧率。
