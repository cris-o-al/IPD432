# Uso normal (diseno final sin ILA):
#   vivado -mode batch -source build_vivado.tcl -nojournal -nolog
# Uso con ILA (para reproducir medicion de latencia en hardware):
#   vivado -mode batch -source build_vivado.tcl -nojournal -nolog -tclargs ila

set t_start [clock seconds]
set enable_ila [expr {[lsearch -exact $argv "ila"] >= 0}]

set base_dir [file dirname [file normalize [info script]]]
set proj_dir [file join $base_dir "vivado_proj"]
set rtl_dir  [file join $base_dir "rtl"]
set hls_vdir [file join $base_dir "hls" "hls_act2_2" "sol_p64" "syn" "verilog"]
set xdc_file [file join $base_dir "constraints" "constraints.xdc"]
set out_dir  [file join $base_dir "vivado_out"]
file mkdir $out_dir

# Verifica que el paso previo de Vitis HLS haya regenerado el RTL de vector_core
if {![file isdirectory $hls_vdir] || [llength [glob -nocomplain [file join $hls_vdir "*.v"]]] == 0} {
    error "No se encontraron archivos Verilog HLS en '$hls_vdir'. Ejecute primero: cd hls && vitis-run --mode hls --tcl run_hls_final.tcl"
}

create_project -force coprocessor_t4 $proj_dir -part xc7a100tcsg324-1

# Add RTL sources
add_files [glob [file join $rtl_dir "*.sv"]]
add_files [glob [file join $rtl_dir "*.v"]]
add_files [glob [file join $hls_vdir "*.v"]]
add_files -fileset constrs_1 $xdc_file

if {$enable_ila} {
    puts "=== Modo ENABLE_ILA activado: generando IP ila_0 ==="
    create_ip -name ila -vendor xilinx.com -library ip -module_name ila_0
    set_property -dict [list \
        CONFIG.C_NUM_OF_PROBES {7} \
        CONFIG.C_DATA_DEPTH {1024} \
        CONFIG.C_PROBE0_WIDTH {1} \
        CONFIG.C_PROBE1_WIDTH {1} \
        CONFIG.C_PROBE2_WIDTH {1} \
        CONFIG.C_PROBE3_WIDTH {1} \
        CONFIG.C_PROBE4_WIDTH {3} \
        CONFIG.C_PROBE5_WIDTH {16} \
        CONFIG.C_PROBE6_WIDTH {32} \
    ] [get_ips ila_0]
    generate_target all [get_ips ila_0]
    set_property verilog_define {ENABLE_ILA=1} [current_fileset]
}

update_compile_order -fileset sources_1
set_property top top [current_fileset]
update_compile_order -fileset sources_1

# Run Synthesis
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%" || [string match "*ERROR*" [get_property STATUS [get_runs synth_1]]]} {
    error "La sintesis (synth_1) fallo con estado: [get_property STATUS [get_runs synth_1]]"
}
open_run synth_1
report_utilization -file [file join $out_dir "util_synth.rpt"]
close_design

# Run Implementation + Bitstream
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%" || [string match "*ERROR*" [get_property STATUS [get_runs impl_1]]]} {
    error "La implementacion/bitstream (impl_1) fallo con estado: [get_property STATUS [get_runs impl_1]]"
}
open_run impl_1
report_utilization -file [file join $out_dir "util_impl.rpt"]
report_utilization -hierarchical -file [file join $out_dir "util_hier_impl.rpt"]
report_timing_summary -file [file join $out_dir "timing_impl.rpt"]

set bit_file [file join $proj_dir "coprocessor_t4.runs" "impl_1" "top.bit"]
set ltx_file [file join $proj_dir "coprocessor_t4.runs" "impl_1" "top.ltx"]
if {[file exists $bit_file]} { file copy -force $bit_file [file join $out_dir "top.bit"] }
if {[file exists $ltx_file]} { file copy -force $ltx_file [file join $out_dir "top.ltx"] }

set elapsed [expr {[clock seconds] - $t_start}]
puts "=== BUILD COMPLETADO en $elapsed segundos (ENABLE_ILA=$enable_ila) ==="

close_design
close_project
exit
