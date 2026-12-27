/**
 * @file tb_vector_core.cpp
 * @brief Testbench C++ con golden reference para validar vector_core (C-sim y Co-sim).
 *
 * Ejecuta 20 pruebas (10 DotProd + 10 EucDist): vectores nulos, saturacion maxima
 * (1023), diferencias extremas (1023 vs 0 y 0 vs 1023) y 6 pares aleatorios de 10 bits.
 */
#include <iostream>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include "vector_core.h"

// Modelo de referencia para Producto Punto: sum(A[i] * B[i])
static uint32_t golden_dot(const uint16_t A[N_ELEM], const uint16_t B[N_ELEM]) {
    uint64_t sum = 0;
    for (int i = 0; i < N_ELEM; i++) {
        sum += (uint64_t)A[i] * (uint64_t)B[i];
    }
    return (uint32_t)sum;
}

// Modelo de referencia para Distancia Euclideana redondeada (equiv. a hls::sqrt)
static uint32_t golden_euc(const uint16_t A[N_ELEM], const uint16_t B[N_ELEM]) {
    uint64_t sum = 0;
    for (int i = 0; i < N_ELEM; i++) {
        int64_t d = (int64_t)A[i] - (int64_t)B[i];
        sum += (uint64_t)(d * d);
    }
    return (uint32_t)std::round(std::sqrt((double)sum));
}

int main() {
    data_t A_hls[N_ELEM], B_hls[N_ELEM];
    uint16_t A_ref[N_ELEM], B_ref[N_ELEM];
    res_t hw_res = 0;
    int errors = 0;

    std::srand(42);

    for (int t = 0; t < 10; t++) {
        for (int i = 0; i < N_ELEM; i++) {
            uint16_t a, b;
            if (t == 0) { a = 0; b = 0; }
            else if (t == 1) { a = 1023; b = 1023; }
            else if (t == 2) { a = 1023; b = 0; }
            else if (t == 3) { a = 0; b = 1023; }
            else { a = std::rand() & 0x3FF; b = std::rand() & 0x3FF; }
            A_ref[i] = a; B_ref[i] = b;
            A_hls[i] = a; B_hls[i] = b;
        }

        uint32_t ref_dot = golden_dot(A_ref, B_ref);
        vector_core(A_hls, B_hls, OP_DOTPROD, &hw_res);
        if ((uint32_t)hw_res != ref_dot) {
            std::cout << "ERROR DotProd test " << t << ": got " << hw_res << " expected " << ref_dot << std::endl;
            errors++;
        }

        uint32_t ref_euc = golden_euc(A_ref, B_ref);
        vector_core(A_hls, B_hls, OP_EUCDIST, &hw_res);
        if ((uint32_t)hw_res != ref_euc) {
            std::cout << "ERROR EucDist test " << t << ": got " << hw_res << " expected " << ref_euc << std::endl;
            errors++;
        }
    }

    if (errors == 0) {
        std::cout << "ALL 20 TESTS (10 DotProd + 10 EucDist) PASSED!" << std::endl;
        return 0;
    } else {
        std::cout << "FAILED with " << errors << " errors." << std::endl;
        return 1;
    }
}
