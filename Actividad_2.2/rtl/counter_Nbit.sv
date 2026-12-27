`timescale 1ns / 1ps

// Contador binario ascendente de N bits (selector de digito para 7 segmentos).
module counter_Nbit #(parameter N = 4)(
    input logic clk, reset,
    output logic [N-1:0] count
    );
    
    always_ff @(posedge clk) begin
        if (reset)
            count <= 'd0;
        else
            count <= count+1;  
    end
endmodule
