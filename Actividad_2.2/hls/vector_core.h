#ifndef VECTOR_CORE_H
#define VECTOR_CORE_H

#include <ap_int.h>
#include <hls_math.h>

#define N_ELEM 1024
#define OP_DOTPROD 3
#define OP_EUCDIST 4

typedef ap_uint<10> data_t;
typedef ap_uint<32> res_t;
typedef ap_uint<3>  op_t;

void vector_core(
    data_t A[N_ELEM],
    data_t B[N_ELEM],
    op_t opcode,
    res_t *result
);

#endif
