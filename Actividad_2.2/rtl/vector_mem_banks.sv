`timescale 1ns / 1ps

// =============================================================================
// vector_mem_banks.sv
// Banco de memorias distribuidas (LUTRAM / RAM32M) organizado en P=64 bancos
// ciclicos de DEPTH=16 elementos de W=10 bits (total 1024 elementos).
// - Mapeo ciclico: indice de banco = addr[5:0], direccion interna = addr[9:6].
// - Lectura paralela de 64 bancos (1 ciclo de latencia registrada) para
//   acoplarse directamente a las interfaces ap_memory del nucleo HLS.
// - Lectura aleatoria por elemento (tx_addr -> tx_q) para soportar readVec.
// =============================================================================
module vector_mem_banks #(
    parameter int P = 64,
    parameter int DEPTH = 16,
    parameter int W = 10
)(
    input  logic         clk,
    // Write port (from RX_Logic via UART)
    input  logic         wea,
    input  logic [9:0]   wr_addr,
    input  logic [W-1:0] wr_data,
    // Core parallel read ports (64 banks)
    input  logic         core_active,
    input  logic [3:0]   core_addr [0:P-1],
    input  logic         core_ce   [0:P-1],
    output logic [W-1:0] core_q    [0:P-1],
    // TX random read port (for readVec)
    input  logic [9:0]   tx_addr,
    output logic [W-1:0] tx_q
);
    // Registro de 1 ciclo del banco seleccionado para alinear el MUX 64:1
    // con la latencia de lectura sincrona de los bancos (q_reg).
    logic [5:0] tx_bank_d1;
    always_ff @(posedge clk) begin
        tx_bank_d1 <= tx_addr[5:0];
    end

    genvar k;
    generate
        for (k = 0; k < P; k++) begin : gen_bank
            (* ram_style = "distributed" *) logic [W-1:0] mem [0:DEPTH-1];
            logic         bank_we;
            logic [3:0]   rd_addr;
            logic         rd_ce;
            logic [W-1:0] q_reg;

            // Decodificacion de escritura ciclica y arbitraje de lectura (core vs TX)
            assign bank_we = wea && (wr_addr[5:0] == k[5:0]);
            assign rd_addr = core_active ? core_addr[k] : tx_addr[9:6];
            assign rd_ce   = core_active ? core_ce[k]   : (tx_addr[5:0] == k[5:0]);

            always_ff @(posedge clk) begin
                if (bank_we) begin
                    mem[wr_addr[9:6]] <= wr_data;
                end
                if (rd_ce) begin
                    q_reg <= mem[rd_addr];
                end
            end

            assign core_q[k] = q_reg;
        end
    endgenerate

    // Multiplexor 64:1 hacia TX_logic para el comando readVec
    assign tx_q = core_q[tx_bank_d1];
endmodule
