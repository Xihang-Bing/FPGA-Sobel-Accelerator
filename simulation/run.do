# Run from the repository root: vsim -c -do simulation/run.do
onerror {quit -code 1 -force}
onbreak {resume}
if {![file exists simulation/build]} {file mkdir simulation/build}
vlib simulation/build/work
vmap work simulation/build/work
set sources [glob rtl/*.v]
set sources [lsearch -all -inline -not -glob $sources *uart_image_input_top.v]
set benches [glob simulation/tb_*.v]
set benches [lsearch -all -inline -not -glob $benches *tb_uart_image_input.v]
eval vlog -work work $sources $benches
foreach tb {tb_pixel_position tb_pixel_stream tb_line_buffer_3x3 tb_sobel_core tb_sobel_pipeline tb_sobel_stream_top tb_uart_rx tb_uart_tx tb_uart_frame_parser tb_sobel_uart_bridge} {
    echo "TEST_BEGIN $tb"
    vsim -onfinish stop work.$tb
    run -all
    if {$tb ne "tb_uart_rx"} {
        set errors [examine -radix decimal sim:/$tb/error_count]
        if {$errors != 0} {quit -code 1 -force}
    }
    echo "TEST_END $tb"
    quit -sim
}
quit -code 0 -force
