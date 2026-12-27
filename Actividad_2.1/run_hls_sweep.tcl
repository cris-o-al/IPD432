# Actividad 2.1: Barrido de 16 combinaciones (UNROLL x ARRAY_PARTITION block)
# para sum_vector_elements (N = 64, char) a 10 ns sobre xc7a100tcsg324-1.
# Uso: vitis-run --mode hls --tcl run_hls_sweep.tcl

set base_dir [file dirname [file normalize [info script]]]
cd $base_dir
set tmpl_file [file join $base_dir "sum_vector_elements.c.tmpl"]
set src_dir   [file join $base_dir "src_gen"]
file mkdir $src_dir
set active_c  [file join $src_dir "sum_vector_elements.c"]

set fp [open $tmpl_file r]
set tmpl [read $fp]
close $fp

# Create dummy initial file so add_files succeeds
set out [open $active_c w]
puts -nonewline $out [string map [list "XXX" 1 "YYY" 1] $tmpl]
close $out

set proj_name "hls_act2_1"
open_project -reset $proj_name
set_top sum_vector_elements
add_files $active_c

set unroll_factors {1 8 16 32}
set part_factors   {1 8 16 32}

foreach u $unroll_factors {
    foreach p $part_factors {
        set sol_name "sol_u${u}_p${p}"

        set code [string map [list "XXX" $p "YYY" $u] $tmpl]
        set out [open $active_c w]
        puts -nonewline $out $code
        close $out

        open_solution -reset $sol_name
        set_part {xc7a100tcsg324-1}
        create_clock -period 10 -name default
        csynth_design
        close_solution
    }
}

close_project
exit
