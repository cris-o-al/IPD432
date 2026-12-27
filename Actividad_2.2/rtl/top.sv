`timescale 1ns / 1ps

module top #(
    parameter int W = 10,
    parameter int N = 1024,
    parameter int P = 64
)(
    input  logic       clk,
    input  logic       resetN,
    input  logic       rx,
    output logic       tx,
    output logic [6:0] seg,
    output logic [7:0] an,
    output logic       dp
);
    localparam int SYS_CLK_FREQ = 100_000_000;
    logic reset;
    assign reset = ~resetN;

    // 1. UART (100 MHz, 115200 baud)
    logic [7:0] rx_data, tx_data;
    logic rx_ready, tx_start, tx_busy;

    uart_basic #(
        .CLK_FREQUENCY(SYS_CLK_FREQ)
    ) uart_inst (
        .clk(clk),
        .reset(reset),
        .rx(rx),
        .rx_data(rx_data),
        .rx_ready(rx_ready),
        .tx(tx),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx_busy(tx_busy)
    );

    // 2. RX Controller
    logic wea_A, wea_B;
    logic [9:0]  write_address;
    logic [10:0] write_data;
    logic        read_start;
    logic [1:0]  read_bram_sel;
    logic        start_calc;
    logic [2:0]  opcode_core;

    RX_Logic #(.N(N)) FSM_RX (
        .clk(clk),
        .rst(reset),
        .rx_ready(rx_ready),
        .rx_data(rx_data),
        .ena_A(),
        .ena_B(),
        .wea_A(wea_A),
        .wea_B(wea_B),
        .write_address(write_address),
        .write_data(write_data),
        .read_start(read_start),
        .read_bram_sel(read_bram_sel),
        .start_calc(start_calc),
        .opcode_core(opcode_core)
    );

    // 3. Partitioned Vector Memory Banks (64 banks x 16 elements x 10 bits)
    logic [9:0]   tx_read_address;
    logic [W-1:0] tx_q_A, tx_q_B;

    logic         core_ap_start, core_ap_done, core_ap_idle, core_ap_ready;
    logic         core_active;
    logic [3:0]   A_addr [0:P-1];
    logic         A_ce   [0:P-1];
    logic [W-1:0] A_q    [0:P-1];
    logic [3:0]   B_addr [0:P-1];
    logic         B_ce   [0:P-1];
    logic [W-1:0] B_q    [0:P-1];

    assign core_active = core_ap_start | (~core_ap_idle);

    vector_mem_banks #(.P(P), .DEPTH(N/P), .W(W)) MEM_A (
        .clk(clk),
        .wea(wea_A),
        .wr_addr(write_address),
        .wr_data(write_data[W-1:0]),
        .core_active(core_active),
        .core_addr(A_addr),
        .core_ce(A_ce),
        .core_q(A_q),
        .tx_addr(tx_read_address),
        .tx_q(tx_q_A)
    );

    vector_mem_banks #(.P(P), .DEPTH(N/P), .W(W)) MEM_B (
        .clk(clk),
        .wea(wea_B),
        .wr_addr(write_address),
        .wr_data(write_data[W-1:0]),
        .core_active(core_active),
        .core_addr(B_addr),
        .core_ce(B_ce),
        .core_q(B_q),
        .tx_addr(tx_read_address),
        .tx_q(tx_q_B)
    );

    // 4. HLS Handshake (con contador de ciclos opcional para caracterizacion ILA)
    logic [31:0] core_result, scalar_result_reg;
    logic        core_result_ap_vld;
    logic        calc_done;
`ifdef ENABLE_ILA
    logic [15:0] core_cycles;
    logic        counting;
`endif

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            core_ap_start     <= 1'b0;
            scalar_result_reg <= 32'd0;
            calc_done         <= 1'b0;
`ifdef ENABLE_ILA
            core_cycles       <= 16'd0;
            counting          <= 1'b0;
`endif
        end else begin
            calc_done <= 1'b0;

            if (start_calc) begin
                core_ap_start <= 1'b1;
`ifdef ENABLE_ILA
                core_cycles   <= 16'd0;
                counting      <= 1'b1;
`endif
            end else if (core_ap_ready) begin
                core_ap_start <= 1'b0;
            end

`ifdef ENABLE_ILA
            if (counting && !core_ap_done) begin
                core_cycles <= core_cycles + 16'd1;
            end
`endif

            if (core_result_ap_vld) begin
                scalar_result_reg <= core_result;
            end

            if (core_ap_done) begin
                calc_done <= 1'b1;
`ifdef ENABLE_ILA
                counting  <= 1'b0;
`endif
            end
        end
    end

    // 5. HLS Processing Core (vector_core)
    vector_core u_vector_core (
        .ap_clk(clk),
        .ap_rst(reset),
        .ap_start(core_ap_start),
        .ap_done(core_ap_done),
        .ap_idle(core_ap_idle),
        .ap_ready(core_ap_ready),
        .A_0_address0(A_addr[0]), .A_0_ce0(A_ce[0]), .A_0_q0(A_q[0]),
        .A_1_address0(A_addr[1]), .A_1_ce0(A_ce[1]), .A_1_q0(A_q[1]),
        .A_2_address0(A_addr[2]), .A_2_ce0(A_ce[2]), .A_2_q0(A_q[2]),
        .A_3_address0(A_addr[3]), .A_3_ce0(A_ce[3]), .A_3_q0(A_q[3]),
        .A_4_address0(A_addr[4]), .A_4_ce0(A_ce[4]), .A_4_q0(A_q[4]),
        .A_5_address0(A_addr[5]), .A_5_ce0(A_ce[5]), .A_5_q0(A_q[5]),
        .A_6_address0(A_addr[6]), .A_6_ce0(A_ce[6]), .A_6_q0(A_q[6]),
        .A_7_address0(A_addr[7]), .A_7_ce0(A_ce[7]), .A_7_q0(A_q[7]),
        .A_8_address0(A_addr[8]), .A_8_ce0(A_ce[8]), .A_8_q0(A_q[8]),
        .A_9_address0(A_addr[9]), .A_9_ce0(A_ce[9]), .A_9_q0(A_q[9]),
        .A_10_address0(A_addr[10]), .A_10_ce0(A_ce[10]), .A_10_q0(A_q[10]),
        .A_11_address0(A_addr[11]), .A_11_ce0(A_ce[11]), .A_11_q0(A_q[11]),
        .A_12_address0(A_addr[12]), .A_12_ce0(A_ce[12]), .A_12_q0(A_q[12]),
        .A_13_address0(A_addr[13]), .A_13_ce0(A_ce[13]), .A_13_q0(A_q[13]),
        .A_14_address0(A_addr[14]), .A_14_ce0(A_ce[14]), .A_14_q0(A_q[14]),
        .A_15_address0(A_addr[15]), .A_15_ce0(A_ce[15]), .A_15_q0(A_q[15]),
        .A_16_address0(A_addr[16]), .A_16_ce0(A_ce[16]), .A_16_q0(A_q[16]),
        .A_17_address0(A_addr[17]), .A_17_ce0(A_ce[17]), .A_17_q0(A_q[17]),
        .A_18_address0(A_addr[18]), .A_18_ce0(A_ce[18]), .A_18_q0(A_q[18]),
        .A_19_address0(A_addr[19]), .A_19_ce0(A_ce[19]), .A_19_q0(A_q[19]),
        .A_20_address0(A_addr[20]), .A_20_ce0(A_ce[20]), .A_20_q0(A_q[20]),
        .A_21_address0(A_addr[21]), .A_21_ce0(A_ce[21]), .A_21_q0(A_q[21]),
        .A_22_address0(A_addr[22]), .A_22_ce0(A_ce[22]), .A_22_q0(A_q[22]),
        .A_23_address0(A_addr[23]), .A_23_ce0(A_ce[23]), .A_23_q0(A_q[23]),
        .A_24_address0(A_addr[24]), .A_24_ce0(A_ce[24]), .A_24_q0(A_q[24]),
        .A_25_address0(A_addr[25]), .A_25_ce0(A_ce[25]), .A_25_q0(A_q[25]),
        .A_26_address0(A_addr[26]), .A_26_ce0(A_ce[26]), .A_26_q0(A_q[26]),
        .A_27_address0(A_addr[27]), .A_27_ce0(A_ce[27]), .A_27_q0(A_q[27]),
        .A_28_address0(A_addr[28]), .A_28_ce0(A_ce[28]), .A_28_q0(A_q[28]),
        .A_29_address0(A_addr[29]), .A_29_ce0(A_ce[29]), .A_29_q0(A_q[29]),
        .A_30_address0(A_addr[30]), .A_30_ce0(A_ce[30]), .A_30_q0(A_q[30]),
        .A_31_address0(A_addr[31]), .A_31_ce0(A_ce[31]), .A_31_q0(A_q[31]),
        .A_32_address0(A_addr[32]), .A_32_ce0(A_ce[32]), .A_32_q0(A_q[32]),
        .A_33_address0(A_addr[33]), .A_33_ce0(A_ce[33]), .A_33_q0(A_q[33]),
        .A_34_address0(A_addr[34]), .A_34_ce0(A_ce[34]), .A_34_q0(A_q[34]),
        .A_35_address0(A_addr[35]), .A_35_ce0(A_ce[35]), .A_35_q0(A_q[35]),
        .A_36_address0(A_addr[36]), .A_36_ce0(A_ce[36]), .A_36_q0(A_q[36]),
        .A_37_address0(A_addr[37]), .A_37_ce0(A_ce[37]), .A_37_q0(A_q[37]),
        .A_38_address0(A_addr[38]), .A_38_ce0(A_ce[38]), .A_38_q0(A_q[38]),
        .A_39_address0(A_addr[39]), .A_39_ce0(A_ce[39]), .A_39_q0(A_q[39]),
        .A_40_address0(A_addr[40]), .A_40_ce0(A_ce[40]), .A_40_q0(A_q[40]),
        .A_41_address0(A_addr[41]), .A_41_ce0(A_ce[41]), .A_41_q0(A_q[41]),
        .A_42_address0(A_addr[42]), .A_42_ce0(A_ce[42]), .A_42_q0(A_q[42]),
        .A_43_address0(A_addr[43]), .A_43_ce0(A_ce[43]), .A_43_q0(A_q[43]),
        .A_44_address0(A_addr[44]), .A_44_ce0(A_ce[44]), .A_44_q0(A_q[44]),
        .A_45_address0(A_addr[45]), .A_45_ce0(A_ce[45]), .A_45_q0(A_q[45]),
        .A_46_address0(A_addr[46]), .A_46_ce0(A_ce[46]), .A_46_q0(A_q[46]),
        .A_47_address0(A_addr[47]), .A_47_ce0(A_ce[47]), .A_47_q0(A_q[47]),
        .A_48_address0(A_addr[48]), .A_48_ce0(A_ce[48]), .A_48_q0(A_q[48]),
        .A_49_address0(A_addr[49]), .A_49_ce0(A_ce[49]), .A_49_q0(A_q[49]),
        .A_50_address0(A_addr[50]), .A_50_ce0(A_ce[50]), .A_50_q0(A_q[50]),
        .A_51_address0(A_addr[51]), .A_51_ce0(A_ce[51]), .A_51_q0(A_q[51]),
        .A_52_address0(A_addr[52]), .A_52_ce0(A_ce[52]), .A_52_q0(A_q[52]),
        .A_53_address0(A_addr[53]), .A_53_ce0(A_ce[53]), .A_53_q0(A_q[53]),
        .A_54_address0(A_addr[54]), .A_54_ce0(A_ce[54]), .A_54_q0(A_q[54]),
        .A_55_address0(A_addr[55]), .A_55_ce0(A_ce[55]), .A_55_q0(A_q[55]),
        .A_56_address0(A_addr[56]), .A_56_ce0(A_ce[56]), .A_56_q0(A_q[56]),
        .A_57_address0(A_addr[57]), .A_57_ce0(A_ce[57]), .A_57_q0(A_q[57]),
        .A_58_address0(A_addr[58]), .A_58_ce0(A_ce[58]), .A_58_q0(A_q[58]),
        .A_59_address0(A_addr[59]), .A_59_ce0(A_ce[59]), .A_59_q0(A_q[59]),
        .A_60_address0(A_addr[60]), .A_60_ce0(A_ce[60]), .A_60_q0(A_q[60]),
        .A_61_address0(A_addr[61]), .A_61_ce0(A_ce[61]), .A_61_q0(A_q[61]),
        .A_62_address0(A_addr[62]), .A_62_ce0(A_ce[62]), .A_62_q0(A_q[62]),
        .A_63_address0(A_addr[63]), .A_63_ce0(A_ce[63]), .A_63_q0(A_q[63]),
        .B_0_address0(B_addr[0]), .B_0_ce0(B_ce[0]), .B_0_q0(B_q[0]),
        .B_1_address0(B_addr[1]), .B_1_ce0(B_ce[1]), .B_1_q0(B_q[1]),
        .B_2_address0(B_addr[2]), .B_2_ce0(B_ce[2]), .B_2_q0(B_q[2]),
        .B_3_address0(B_addr[3]), .B_3_ce0(B_ce[3]), .B_3_q0(B_q[3]),
        .B_4_address0(B_addr[4]), .B_4_ce0(B_ce[4]), .B_4_q0(B_q[4]),
        .B_5_address0(B_addr[5]), .B_5_ce0(B_ce[5]), .B_5_q0(B_q[5]),
        .B_6_address0(B_addr[6]), .B_6_ce0(B_ce[6]), .B_6_q0(B_q[6]),
        .B_7_address0(B_addr[7]), .B_7_ce0(B_ce[7]), .B_7_q0(B_q[7]),
        .B_8_address0(B_addr[8]), .B_8_ce0(B_ce[8]), .B_8_q0(B_q[8]),
        .B_9_address0(B_addr[9]), .B_9_ce0(B_ce[9]), .B_9_q0(B_q[9]),
        .B_10_address0(B_addr[10]), .B_10_ce0(B_ce[10]), .B_10_q0(B_q[10]),
        .B_11_address0(B_addr[11]), .B_11_ce0(B_ce[11]), .B_11_q0(B_q[11]),
        .B_12_address0(B_addr[12]), .B_12_ce0(B_ce[12]), .B_12_q0(B_q[12]),
        .B_13_address0(B_addr[13]), .B_13_ce0(B_ce[13]), .B_13_q0(B_q[13]),
        .B_14_address0(B_addr[14]), .B_14_ce0(B_ce[14]), .B_14_q0(B_q[14]),
        .B_15_address0(B_addr[15]), .B_15_ce0(B_ce[15]), .B_15_q0(B_q[15]),
        .B_16_address0(B_addr[16]), .B_16_ce0(B_ce[16]), .B_16_q0(B_q[16]),
        .B_17_address0(B_addr[17]), .B_17_ce0(B_ce[17]), .B_17_q0(B_q[17]),
        .B_18_address0(B_addr[18]), .B_18_ce0(B_ce[18]), .B_18_q0(B_q[18]),
        .B_19_address0(B_addr[19]), .B_19_ce0(B_ce[19]), .B_19_q0(B_q[19]),
        .B_20_address0(B_addr[20]), .B_20_ce0(B_ce[20]), .B_20_q0(B_q[20]),
        .B_21_address0(B_addr[21]), .B_21_ce0(B_ce[21]), .B_21_q0(B_q[21]),
        .B_22_address0(B_addr[22]), .B_22_ce0(B_ce[22]), .B_22_q0(B_q[22]),
        .B_23_address0(B_addr[23]), .B_23_ce0(B_ce[23]), .B_23_q0(B_q[23]),
        .B_24_address0(B_addr[24]), .B_24_ce0(B_ce[24]), .B_24_q0(B_q[24]),
        .B_25_address0(B_addr[25]), .B_25_ce0(B_ce[25]), .B_25_q0(B_q[25]),
        .B_26_address0(B_addr[26]), .B_26_ce0(B_ce[26]), .B_26_q0(B_q[26]),
        .B_27_address0(B_addr[27]), .B_27_ce0(B_ce[27]), .B_27_q0(B_q[27]),
        .B_28_address0(B_addr[28]), .B_28_ce0(B_ce[28]), .B_28_q0(B_q[28]),
        .B_29_address0(B_addr[29]), .B_29_ce0(B_ce[29]), .B_29_q0(B_q[29]),
        .B_30_address0(B_addr[30]), .B_30_ce0(B_ce[30]), .B_30_q0(B_q[30]),
        .B_31_address0(B_addr[31]), .B_31_ce0(B_ce[31]), .B_31_q0(B_q[31]),
        .B_32_address0(B_addr[32]), .B_32_ce0(B_ce[32]), .B_32_q0(B_q[32]),
        .B_33_address0(B_addr[33]), .B_33_ce0(B_ce[33]), .B_33_q0(B_q[33]),
        .B_34_address0(B_addr[34]), .B_34_ce0(B_ce[34]), .B_34_q0(B_q[34]),
        .B_35_address0(B_addr[35]), .B_35_ce0(B_ce[35]), .B_35_q0(B_q[35]),
        .B_36_address0(B_addr[36]), .B_36_ce0(B_ce[36]), .B_36_q0(B_q[36]),
        .B_37_address0(B_addr[37]), .B_37_ce0(B_ce[37]), .B_37_q0(B_q[37]),
        .B_38_address0(B_addr[38]), .B_38_ce0(B_ce[38]), .B_38_q0(B_q[38]),
        .B_39_address0(B_addr[39]), .B_39_ce0(B_ce[39]), .B_39_q0(B_q[39]),
        .B_40_address0(B_addr[40]), .B_40_ce0(B_ce[40]), .B_40_q0(B_q[40]),
        .B_41_address0(B_addr[41]), .B_41_ce0(B_ce[41]), .B_41_q0(B_q[41]),
        .B_42_address0(B_addr[42]), .B_42_ce0(B_ce[42]), .B_42_q0(B_q[42]),
        .B_43_address0(B_addr[43]), .B_43_ce0(B_ce[43]), .B_43_q0(B_q[43]),
        .B_44_address0(B_addr[44]), .B_44_ce0(B_ce[44]), .B_44_q0(B_q[44]),
        .B_45_address0(B_addr[45]), .B_45_ce0(B_ce[45]), .B_45_q0(B_q[45]),
        .B_46_address0(B_addr[46]), .B_46_ce0(B_ce[46]), .B_46_q0(B_q[46]),
        .B_47_address0(B_addr[47]), .B_47_ce0(B_ce[47]), .B_47_q0(B_q[47]),
        .B_48_address0(B_addr[48]), .B_48_ce0(B_ce[48]), .B_48_q0(B_q[48]),
        .B_49_address0(B_addr[49]), .B_49_ce0(B_ce[49]), .B_49_q0(B_q[49]),
        .B_50_address0(B_addr[50]), .B_50_ce0(B_ce[50]), .B_50_q0(B_q[50]),
        .B_51_address0(B_addr[51]), .B_51_ce0(B_ce[51]), .B_51_q0(B_q[51]),
        .B_52_address0(B_addr[52]), .B_52_ce0(B_ce[52]), .B_52_q0(B_q[52]),
        .B_53_address0(B_addr[53]), .B_53_ce0(B_ce[53]), .B_53_q0(B_q[53]),
        .B_54_address0(B_addr[54]), .B_54_ce0(B_ce[54]), .B_54_q0(B_q[54]),
        .B_55_address0(B_addr[55]), .B_55_ce0(B_ce[55]), .B_55_q0(B_q[55]),
        .B_56_address0(B_addr[56]), .B_56_ce0(B_ce[56]), .B_56_q0(B_q[56]),
        .B_57_address0(B_addr[57]), .B_57_ce0(B_ce[57]), .B_57_q0(B_q[57]),
        .B_58_address0(B_addr[58]), .B_58_ce0(B_ce[58]), .B_58_q0(B_q[58]),
        .B_59_address0(B_addr[59]), .B_59_ce0(B_ce[59]), .B_59_q0(B_q[59]),
        .B_60_address0(B_addr[60]), .B_60_ce0(B_ce[60]), .B_60_q0(B_q[60]),
        .B_61_address0(B_addr[61]), .B_61_ce0(B_ce[61]), .B_61_q0(B_q[61]),
        .B_62_address0(B_addr[62]), .B_62_ce0(B_ce[62]), .B_62_q0(B_q[62]),
        .B_63_address0(B_addr[63]), .B_63_ce0(B_ce[63]), .B_63_q0(B_q[63]),
        .opcode(opcode_core),
        .result(core_result),
        .result_ap_vld(core_result_ap_vld)
    );

    // 6. TX Controller
    logic is_scalar_core;
    assign is_scalar_core = (opcode_core == 3'd3) || (opcode_core == 3'd4);

    TX_logic #(.N(N)) FSM_TX (
        .clk(clk),
        .rst(reset),
        .tx_busy(tx_busy),
        .read_start(read_start),
        .read_bram_sel(read_bram_sel),
        .calc_done(calc_done),
        .is_scalar(is_scalar_core),
        .scalar_data(scalar_result_reg),
        .data_bram_A({1'b0, tx_q_A}),
        .data_bram_B({1'b0, tx_q_B}),
        .data_bram_C(12'd0),
        .read_address(tx_read_address),
        .read_enable_A(),
        .read_enable_B(),
        .read_enable_C(),
        .tx_data(tx_data),
        .tx_start(tx_start),
        .shift_pulse()
    );

    // 7. 7-Segment Hex Display (32 bits -> 8 hex digits)
    logic system_busy;
    assign system_busy = core_active | read_start | wea_A | wea_B;

    segments_display_driver #(
        .CLK_FREQ_HZ(SYS_CLK_FREQ),
        .REFRESH_FREQ_HZ(8_000),
        .DP_POSITION(8)
    ) DISPLAY_DRIVER (
        .clk(clk),
        .rst(reset),
        .bin_data(scalar_result_reg),
        .trigger_dd(calc_done & is_scalar_core),
        .system_busy(system_busy),
        .valid_scalar(calc_done & is_scalar_core),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

`ifdef ENABLE_ILA
    // 8. ILA opcional para medicion de latencia en hardware (vivado ... -tclargs ila)
    ila_0 u_ila (
        .clk(clk),
        .probe0(core_ap_start),
        .probe1(core_ap_done),
        .probe2(core_ap_idle),
        .probe3(core_result_ap_vld),
        .probe4(opcode_core),
        .probe5(core_cycles),
        .probe6(core_result)
    );
`endif
endmodule
