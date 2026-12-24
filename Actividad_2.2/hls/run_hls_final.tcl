# Regenera la solucion final sol_p64 (PAR_FACTOR=64, PIPELINE II=1, multiplicador compartido)
# Uso: vitis-run --mode hls --tcl run_hls_final.tcl

set base_dir [file dirname [file normalize [info script]]]

open_project -reset "hls_act2_2"
set_top vector_core
add_files [file join $base_dir "vector_core.cpp"]
add_files [file join $base_dir "vector_core.h"]
add_files -tb [file join $base_dir "tb_vector_core.cpp"]

open_solution -reset "sol_p64"
set_part {xc7a100tcsg324-1}
create_clock -period 10 -name default

csim_design
csynth_design
# Descomentar la siguiente linea si se desea ejecutar co-simulacion C/RTL (~7 min):
# cosim_design -rtl verilog

close_solution
close_project
exit
