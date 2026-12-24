`timescale 1ns / 1ps

module segments_display_driver #(
    parameter int CLK_FREQ_HZ = 100_000_000,
    parameter int REFRESH_FREQ_HZ = 8_000,
    parameter int DP_POSITION = 8
)(
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] bin_data,
    input  logic        trigger_dd,
    input  logic        system_busy,
    input  logic        valid_scalar,

    output logic [6:0]  seg,
    output logic [7:0]  an,
    output logic        dp
);
    localparam int REFRESH_COUNT_MAX = CLK_FREQ_HZ / REFRESH_FREQ_HZ;

    // Captura de los 32 bits para despliegue hexadecimal completo (8 digitos)
    logic [31:0] hex_reg;
    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            hex_reg <= 32'd0;
        else if (trigger_dd)
            hex_reg <= bin_data;
    end

    logic       pulse_refresco;
    logic [2:0] digit_sel;
    logic [3:0] current_nibble;
    logic [7:0] an_internal;

    pulse_generator #(.COUNTER_MAX(REFRESH_COUNT_MAX)) u_pulse_refresco (
        .clk_in(clk), .reset(rst), .pulse_out(pulse_refresco)
    );

    counter_Nbit #(.N(3)) u_counter_display (
        .clk(pulse_refresco), .reset(rst), .count(digit_sel)
    );

    mux_8to1 u_mux8 (
        .in0(hex_reg[3:0]),   .in1(hex_reg[7:4]),
        .in2(hex_reg[11:8]),  .in3(hex_reg[15:12]),
        .in4(hex_reg[19:16]), .in5(hex_reg[23:20]),
        .in6(hex_reg[27:24]), .in7(hex_reg[31:28]),
        .sel(digit_sel),
        .out(current_nibble)
    );

    HEX_to_sevenSeg u_hex7seg (
        .hex_in(current_nibble),
        .sevenSeg(seg)
    );

    decoder_3to8 u_anode_dec (
        .count(digit_sel),
        .anodes(an_internal)
    );

    logic display_ena;
    assign an = display_ena ? an_internal : 8'b1111_1111;
    always_ff @(posedge clk or posedge rst) begin
        if (rst)
            display_ena <= 1'b0;
        else if (system_busy)
            display_ena <= 1'b0;
        else if (valid_scalar)
            display_ena <= 1'b1;
    end

    assign dp = (DP_POSITION < 8 && digit_sel == DP_POSITION[2:0]) ? 1'b0 : 1'b1;
endmodule
