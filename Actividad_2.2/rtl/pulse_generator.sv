`timescale 1ns / 1ps

// Generador de pulso periodico de 1 ciclo cada COUNTER_MAX ciclos de clk_in
// (utilizado para la frecuencia de refresco de los displays de 7 segmentos).
module pulse_generator #(parameter COUNTER_MAX = 100) 
(   input logic clk_in,
    input logic reset,
    output logic pulse_out );
    localparam DELAY_WIDTH = $clog2(COUNTER_MAX);
    logic [DELAY_WIDTH-1:0] counter = 'd0;
    
    always_ff @(posedge clk_in) begin
        if (reset == 1'b1) begin
            counter <= 'd0;
            pulse_out <= 1'b0;
         end else if (counter == COUNTER_MAX-1) begin
            counter <= 'd0;
            pulse_out <= 1'b1;
         end else begin
            counter <= counter + 'd1;
            pulse_out <= 1'b0;
         end
     end
endmodule
