set base_dir [file dirname [file normalize [info script]]]
set proj_dir [file join $base_dir "vivado_proj"]
set rtl_dir  [file join $base_dir "rtl"]
set hls_vdir [file join $base_dir "hls" "hls_act2_2" "sol_p64" "syn" "verilog"]
set xdc_file [file join $base_dir "constraints" "constraints.xdc"]
set out_dir  [file join $base_dir "vivado_out"]
file mkdir $out_dir

create_project -force coprocessor_t4 $proj_dir -part xc7a100tcsg324-1

# Add RTL sources
add_files [glob [file join $rtl_dir "*.sv"]]
add_files [glob [file join $rtl_dir "*.v"]]
add_files [glob [file join $hls_vdir "*.v"]]
add_files -fileset constrs_1 $xdc_file

update_compile_order -fileset sources_1
set_property top top [current_fileset]
update_compile_order -fileset sources_1

# Run Synthesis
launch_runs synth_1 -jobs 4
wait_on_run synth_1
open_run synth_1
report_utilization -file [file join $out_dir "util_synth.rpt"]
close_design

# Run Implementation + Bitstream
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
open_run impl_1
report_utilization -file [file join $out_dir "util_impl.rpt"]
report_utilization -hierarchical -file [file join $out_dir "util_hier_impl.rpt"]
report_timing_summary -file [file join $out_dir "timing_impl.rpt"]

set bit_file [file join $proj_dir "coprocessor_t4.runs" "impl_1" "top.bit"]
set ltx_file [file join $proj_dir "coprocessor_t4.runs" "impl_1" "top.ltx"]
if {[file exists $bit_file]} { file copy -force $bit_file [file join $out_dir "top.bit"] }
if {[file exists $ltx_file]} { file copy -force $ltx_file [file join $out_dir "top.ltx"] }

close_design
close_project
exit
