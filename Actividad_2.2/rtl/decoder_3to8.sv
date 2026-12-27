`timescale 1ns / 1ps

// Decodificador 3-a-8 activo en bajo para habilitar los anodos del display de 8 digitos
module decoder_3to8 (
    input  logic [2:0] count,
    output logic [7:0] anodes
);
    always_comb begin
        anodes = 8'b1111_1111;
        anodes[count] = 1'b0; // Active-LOW
    end
endmodule