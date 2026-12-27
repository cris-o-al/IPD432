/**
 * @file vector_core.cpp
 * @brief Nucleo HLS de procesamiento vectorial (Producto Punto y Distancia Euclideana).
 *
 * Configuracion final (hls_config.h): PAR_FACTOR=64, USE_PIPELINE=1, USE_SHARED_MUL=1.
 * - Particionado ciclico de A y B en 64 bancos (16 elem/banco) acoplado a UNROLL=64
 *   para evitar conflictos de puertos (HLS 200-448) y lograr II=1.
 * - Multiplexacion previa de operandos (op1 * op2) para compartir 64 DSP48E1 y el
 *   arbol sumador entre DotProd y EucDist sin penalizar latencia.
 * - Acumulador de 30 bits: max = 1024 * 1023^2 = 1 071 645 696 < 2^30.
 */
#include "vector_core.h"
#include "hls_config.h"

#ifndef PAR_FACTOR
#define PAR_FACTOR 1
#endif

#ifndef USE_PIPELINE
#define USE_PIPELINE 0
#endif

#ifndef USE_SHARED_MUL
#define USE_SHARED_MUL 1
#endif

void vector_core(
    data_t A[N_ELEM],
    data_t B[N_ELEM],
    op_t opcode,
    res_t *result
) {
    // Particionado ciclico: banco = i % PAR_FACTOR, direccion = i / PAR_FACTOR
#if PAR_FACTOR > 1
    #pragma HLS ARRAY_PARTITION variable=A cyclic factor=PAR_FACTOR dim=1
    #pragma HLS ARRAY_PARTITION variable=B cyclic factor=PAR_FACTOR dim=1
#endif

    bool is_euc = (opcode == OP_EUCDIST);
    ap_uint<30> acc = 0;  // Acumulador exacto sin desborde (< 2^30)

    // Lazo principal: 1024 / 64 = 16 iteraciones a II=1
    MAIN_LOOP: for (int i = 0; i < N_ELEM; i++) {
#if USE_PIPELINE == 1
        #pragma HLS PIPELINE II=1
#endif
#if PAR_FACTOR > 1
        #pragma HLS UNROLL factor=PAR_FACTOR
#endif
        // Extension a 11 bits con signo para soportar diferencias negativas [-1023, 1023]
        ap_int<11> a_val = (ap_int<11>)A[i];
        ap_int<11> b_val = (ap_int<11>)B[i];
        ap_uint<21> term;

#if USE_SHARED_MUL == 1
        // Comparticion del banco de 64 multiplicadores DSP48E1 mediante MUX de operandos
        ap_int<11> diff = a_val - b_val;
        ap_int<11> op1 = is_euc ? diff : a_val;
        ap_int<11> op2 = is_euc ? diff : b_val;
        ap_int<22> prod = op1 * op2;
        term = (ap_uint<21>)prod;
#else
        // Variante de referencia sin comparticion (sol_p64_noshare)
        if (is_euc) {
            ap_int<11> diff = a_val - b_val;
            term = (ap_uint<21>)(diff * diff);
        } else {
            term = (ap_uint<21>)(a_val * b_val);
        }
#endif
        acc += term;
    }

    // Raiz cuadrada entera redondeada (std::round) en 8 ciclos para EucDist
    if (is_euc) {
        ap_uint<16> root = hls::sqrt(acc);
        *result = (res_t)root;
    } else {
        *result = (res_t)acc;
    }
}
