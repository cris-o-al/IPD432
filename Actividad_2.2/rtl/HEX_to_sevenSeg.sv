`timescale 1ns / 1ps

// Decodificador hexadecimal (0-9, A-F) a catodos de 7 segmentos activos en bajo (Nexys4 DDR)
module HEX_to_sevenSeg(
    input  logic [3:0] hex_in,
    output logic [6:0] sevenSeg
);
    logic [6:0] sevenSeg_neg;

    always_comb begin
        case (hex_in)
            4'h0: sevenSeg_neg = 7'b1111110;
            4'h1: sevenSeg_neg = 7'b0110000;
            4'h2: sevenSeg_neg = 7'b1101101;
            4'h3: sevenSeg_neg = 7'b1111001;
            4'h4: sevenSeg_neg = 7'b0110011;
            4'h5: sevenSeg_neg = 7'b1011011;
            4'h6: sevenSeg_neg = 7'b1011111;
            4'h7: sevenSeg_neg = 7'b1110000;
            4'h8: sevenSeg_neg = 7'b1111111;
            4'h9: sevenSeg_neg = 7'b1111011;
            4'hA: sevenSeg_neg = 7'b1110111; // A
            4'hB: sevenSeg_neg = 7'b0011111; // b
            4'hC: sevenSeg_neg = 7'b1001110; // C
            4'hD: sevenSeg_neg = 7'b0111101; // d
            4'hE: sevenSeg_neg = 7'b1001111; // E
            4'hF: sevenSeg_neg = 7'b1000111; // F
            default: sevenSeg_neg = 7'b0000000;
        endcase
    end

    assign sevenSeg = ~sevenSeg_neg;
endmodule
