# vivado -mode batch -source vivado/build.tcl -tclargs <new-output-dir> ?project|route|sim?
if {$argc < 1 || $argc > 2} {error "Usage: build.tcl <new-output-dir> ?project|route|sim?"}
set out [file normalize [lindex $argv 0]]
set mode [expr {$argc == 2 ? [lindex $argv 1] : "project"}]
if {$mode ni {project route sim}} {error "Unknown mode: $mode"}
if {[file exists $out]} {error "Choose a new output directory: $out"}
set repo [file normalize [file join [file dirname [info script]] ..]]
create_project sobel_zynq $out -part xc7z020clg400-2
set rtl {}
foreach name {line_buffer_3x3 pixel_position pixel_stream sobel_core sobel_pipeline sobel_stream_top} {
    lappend rtl [file join $repo rtl ${name}.v]
}
add_files -fileset sources_1 -norecurse $rtl
add_files -fileset constrs_1 -norecurse [file join $repo vivado sobel_timing.xdc]
set_property top sobel_stream_top [get_filesets sources_1]
add_files -fileset sim_1 -norecurse [file join $repo simulation tb_sobel_stream_top.v]
set_property top tb_sobel_stream_top [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
if {$mode eq "sim"} {
    set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
    launch_simulation
    run all
    set errors [get_value -radix unsigned /tb_sobel_stream_top/error_count]
    if {$errors ne "0"} {error "Stream testbench error_count: $errors"}
    puts "SOBEL_XSIM_PASS"
    close_sim
}
if {$mode eq "route"} {
    launch_runs impl_1 -to_step route_design -jobs 4
    wait_on_run impl_1
    if {[get_property PROGRESS [get_runs impl_1]] ne "100%" ||
        ![string match "*route_design Complete*" [get_property STATUS [get_runs impl_1]]]} {
        error "Routing did not complete: [get_property STATUS [get_runs impl_1]]"
    }
    open_run impl_1
    report_route_status -file [file join $out route_status.rpt]
    report_timing_summary -report_unconstrained -file [file join $out timing_routed.rpt]
    report_utilization -hierarchical -file [file join $out utilization_routed_hier.rpt]
    set setup [get_timing_paths -delay_type max -max_paths 1]
    set hold [get_timing_paths -delay_type min -max_paths 1]
    if {![llength $setup] || ![llength $hold] ||
        [get_property SLACK $setup] < 0 || [get_property SLACK $hold] < 0} {
        error "Constrained setup/hold timing failed or no paths were analyzed"
    }
}
close_project
