# Exploracion del espacio de diseno (DSE) de vector_core en Vitis HLS (Actividad 2.2)
# Sintetiza baseline, pipeline, factores P=16/32/64/128, sin comparticion y clk=8 ns.
# Uso: vitis-run --mode hls --tcl run_hls_explore.tcl

set base_dir [file dirname [file normalize [info script]]]
cd $base_dir
set cfg_file [file join $base_dir "hls_config.h"]

proc write_cfg {path par pipe share} {
    set fp [open $path w]
    puts $fp "#ifndef HLS_CONFIG_H"
    puts $fp "#define HLS_CONFIG_H"
    puts $fp "#define PAR_FACTOR $par"
    puts $fp "#define USE_PIPELINE $pipe"
    puts $fp "#define USE_SHARED_MUL $share"
    puts $fp "#endif"
    close $fp
}

open_project -reset "hls_act2_2"
set_top vector_core
add_files [file join $base_dir "vector_core.cpp"]
add_files [file join $base_dir "vector_core.h"]
add_files -tb [file join $base_dir "tb_vector_core.cpp"]

# 1. Baseline + C-simulation
write_cfg $cfg_file 1 0 1
open_solution -reset "sol_baseline"
set_part {xc7a100tcsg324-1}
create_clock -period 10 -name default
csim_design
csynth_design
close_solution

# 2. Design space exploration
set configs {
    {sol_pipe        1   1 1 10}
    {sol_p16         16  1 1 10}
    {sol_p32         32  1 1 10}
    {sol_p64         64  1 1 10}
    {sol_p128        128 1 1 10}
    {sol_p64_noshare 64  1 0 10}
    {sol_p64_clk8    64  1 1 8}
}

foreach c $configs {
    lassign $c sol_name par pipe share clk_ns
    write_cfg $cfg_file $par $pipe $share
    open_solution -reset $sol_name
    set_part {xc7a100tcsg324-1}
    create_clock -period $clk_ns -name default
    csynth_design
    close_solution
}

close_project
exit
