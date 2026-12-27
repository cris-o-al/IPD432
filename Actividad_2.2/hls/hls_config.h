// Parametros de sintesis HLS para la configuracion final sol_p64
#ifndef HLS_CONFIG_H
#define HLS_CONFIG_H
#define PAR_FACTOR     64  // Factor de UNROLL y ARRAY_PARTITION ciclico (64 DSP48E1)
#define USE_PIPELINE    1  // Activa PIPELINE II=1 sobre MAIN_LOOP
#define USE_SHARED_MUL  1  // Unifica operandos antes de multiplicar (ahorra 64 mult. LUT)
#endif
