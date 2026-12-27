# Actividad 2.1: Sintesis logica e implementacion out-of-context (OOC) en Vivado
# para las 4 configuraciones mas eficientes por nivel de UNROLL a 10.0 ns.
# Uso: vivado -mode batch -source run_vivado_act2_1.tcl -nojournal -nolog

set base_dir [file dirname [file normalize [info script]]]
cd $base_dir
set hls_dir  [file join $base_dir "hls_act2_1"]
set rpt_dir  [file join $base_dir "vivado_reports"]
file mkdir $rpt_dir

# Create 10ns clock constraint file
set xdc_file [file join $rpt_dir "clk_10ns.xdc"]
set fp [open $xdc_file w]
puts $fp "create_clock -period 10.0 -name ap_clk \[get_ports ap_clk\]"
close $fp

set best_sols {sol_u1_p1 sol_u8_p32 sol_u16_p32 sol_u32_p32}

foreach sol $best_sols {
    set v_dir [file join $hls_dir $sol "syn" "verilog"]
    set v_files [glob -nocomplain [file join $v_dir "*.v"]]
    puts "=== Running Vivado Synth + Impl for $sol ([llength $v_files] Verilog files) ==="

    read_verilog $v_files
    read_xdc $xdc_file
    synth_design -top sum_vector_elements -part xc7a100tcsg324-1 -mode out_of_context
    report_utilization -file [file join $rpt_dir "util_synth_${sol}.rpt"]

    opt_design
    place_design
    route_design
    report_utilization -file [file join $rpt_dir "util_impl_${sol}.rpt"]
    report_timing_summary -file [file join $rpt_dir "timing_impl_${sol}.rpt"]
    close_design
}

exit
