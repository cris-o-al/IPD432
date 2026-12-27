# Actividad 2.1: Barrido de periodo de reloj objetivo (5, 10, 15, 30 ns)
# sobre la configuracion (UNROLL=32, ARRAY_PARTITION=32) en Vitis HLS.
# Uso: vitis-run --mode hls --tcl run_hls_clock_sweep.tcl

set base_dir [file dirname [file normalize [info script]]]
cd $base_dir
set tmpl_file [file join $base_dir "sum_vector_elements.c.tmpl"]
set src_dir   [file join $base_dir "src_gen"]
file mkdir $src_dir
set active_c  [file join $src_dir "sum_vector_elements_clk.c"]

set fp [open $tmpl_file r]
set tmpl [read $fp]
close $fp

set code [string map [list "XXX" 32 "YYY" 32] $tmpl]
set out [open $active_c w]
puts -nonewline $out $code
close $out

open_project -reset "hls_act2_1_clk"
set_top sum_vector_elements
add_files $active_c

foreach period {5 10 15 30} {
    set sol_name "sol_clk${period}"
    open_solution -reset $sol_name
    set_part {xc7a100tcsg324-1}
    create_clock -period $period -name default
    csynth_design
    close_solution
}

close_project
exit
