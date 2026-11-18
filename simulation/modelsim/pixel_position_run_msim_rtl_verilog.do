transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+D:/sobel_proj/rtl {D:/sobel_proj/rtl/pixel_position.v}

vlog -vlog01compat -work work +incdir+D:/sobel_proj/simulation {D:/sobel_proj/simulation/tb_sobel_stream_top.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cycloneive_ver -L rtl_work -L work -voptargs="+acc"  tb_sobel_stream_top

add wave *
view structure
view signals
run -all
