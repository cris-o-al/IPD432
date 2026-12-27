# Regenera la solucion final sol_p64 (PAR_FACTOR=64, PIPELINE II=1, multiplicador compartido)
# Uso (desde Actividad_2.2/hls/ o desde la raiz del repositorio):
#   vitis-run --mode hls --tcl run_hls_final.tcl

set base_dir [file dirname [file normalize [info script]]]
cd $base_dir

# Garantiza que hls_config.h contenga la configuracion final exacta (P=64, II=1, mul compartido)
set cfg_file [file join $base_dir "hls_config.h"]
set fp [open $cfg_file w]
puts $fp "// Parametros de sintesis HLS para la configuracion final sol_p64"
puts $fp "#ifndef HLS_CONFIG_H"
puts $fp "#define HLS_CONFIG_H"
puts $fp "#define PAR_FACTOR     64  // Factor de UNROLL y ARRAY_PARTITION ciclico (64 DSP48E1)"
puts $fp "#define USE_PIPELINE    1  // Activa PIPELINE II=1 sobre MAIN_LOOP"
puts $fp "#define USE_SHARED_MUL  1  // Unifica operandos antes de multiplicar (ahorra 64 mult. LUT)"
puts $fp "#endif"
close $fp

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
