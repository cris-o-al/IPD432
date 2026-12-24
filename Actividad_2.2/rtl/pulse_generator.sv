`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 13.08.2026 17:29:16
// Design Name: 
// Module Name: pulse_generator
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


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
