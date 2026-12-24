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
#if PAR_FACTOR > 1
    #pragma HLS ARRAY_PARTITION variable=A cyclic factor=PAR_FACTOR dim=1
    #pragma HLS ARRAY_PARTITION variable=B cyclic factor=PAR_FACTOR dim=1
#endif

    bool is_euc = (opcode == OP_EUCDIST);
    ap_uint<30> acc = 0;

    MAIN_LOOP: for (int i = 0; i < N_ELEM; i++) {
#if USE_PIPELINE == 1
        #pragma HLS PIPELINE II=1
#endif
#if PAR_FACTOR > 1
        #pragma HLS UNROLL factor=PAR_FACTOR
#endif
        ap_int<11> a_val = (ap_int<11>)A[i];
        ap_int<11> b_val = (ap_int<11>)B[i];
        ap_uint<21> term;

#if USE_SHARED_MUL == 1
        ap_int<11> diff = a_val - b_val;
        ap_int<11> op1 = is_euc ? diff : a_val;
        ap_int<11> op2 = is_euc ? diff : b_val;
        ap_int<22> prod = op1 * op2;
        term = (ap_uint<21>)prod;
#else
        if (is_euc) {
            ap_int<11> diff = a_val - b_val;
            term = (ap_uint<21>)(diff * diff);
        } else {
            term = (ap_uint<21>)(a_val * b_val);
        }
#endif
        acc += term;
    }

    if (is_euc) {
        ap_uint<16> root = hls::sqrt(acc);
        *result = (res_t)root;
    } else {
        *result = (res_t)acc;
    }
}
