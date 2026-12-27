/**
 * @file vector_core.h
 * @brief Definicion de constantes, tipos de precision arbitraria y prototipo
 *        del nucleo HLS vector_core (DotProd y EucDist, N = 1024 x 10 bits).
 */
#ifndef VECTOR_CORE_H
#define VECTOR_CORE_H

#include <ap_int.h>
#include <hls_math.h>

#define N_ELEM     1024  // Largo de los vectores de entrada A y B
#define OP_DOTPROD 3     // Opcode para Producto Punto: sum(A[i] * B[i])
#define OP_EUCDIST 4     // Opcode para Distancia Euclideana: round(sqrt(sum((A[i]-B[i])^2)))

typedef ap_uint<10> data_t;  // Elemento sin signo de 10 bits [0, 1023]
typedef ap_uint<32> res_t;   // Resultado escalar de 32 bits
typedef ap_uint<3>  op_t;    // Codigo de operacion (3 bits)

void vector_core(
    data_t A[N_ELEM],
    data_t B[N_ELEM],
    op_t opcode,
    res_t *result
);

#endif
