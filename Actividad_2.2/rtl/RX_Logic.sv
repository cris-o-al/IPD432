`timescale 1ns / 1ps

module RX_Logic #(
    parameter int N = 1024
)(
    input  logic        clk, rst, rx_ready,
    input  logic [7:0]  rx_data,
    output logic        ena_A, ena_B, wea_A, wea_B,
    output logic [9:0]  write_address,
    output logic [10:0] write_data,
    output logic        read_start,
    output logic [1:0]  read_bram_sel,
    output logic        start_calc,
    output logic [2:0]  opcode_core
);
    logic        wea_gen, ena_gen, addr_rst, addr_inc;
    logic        load_high, capture_cmd;
    logic [9:0]  addr_counter;
    logic [2:0]  temp_high;
    logic        bram_sel;
    
    logic [2:0] temp_high_next;
    logic       bram_sel_next;
    logic [1:0] read_bram_sel_next;
    logic [9:0] addr_counter_next;
    logic [2:0] opcode_core_next;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            temp_high     <= 3'd0;
            bram_sel      <= 1'b0;
            read_bram_sel <= 2'b00;
            addr_counter  <= 10'd0;
            opcode_core   <= 3'd0;
        end else begin
            temp_high     <= temp_high_next;
            bram_sel      <= bram_sel_next;
            read_bram_sel <= read_bram_sel_next;
            addr_counter  <= addr_counter_next;
            opcode_core   <= opcode_core_next;
        end
    end
    
    always_comb begin
        // Asignación por defecto al estado actual para retener memoria
        temp_high_next     = temp_high;
        bram_sel_next      = bram_sel;
        read_bram_sel_next = read_bram_sel;
        addr_counter_next  = addr_counter;
        opcode_core_next   = opcode_core;

        // Decodificación de comandos en estado IDLE
        if (capture_cmd) begin
            if (rx_data == 8'h01 || rx_data == 8'h02) begin //Escribir en vector en memoria A o en memoria B
                bram_sel_next = (rx_data == 8'h02); 
            end else if (rx_data == 8'h03 || rx_data == 8'h04) begin //Leer memoria A o memoria B
                read_bram_sel_next = (rx_data == 8'h04) ? 2'b01 : 2'b00;
                opcode_core_next   = 3'd0;
            end else if (rx_data >= 8'h05 && rx_data <= 8'h09) begin //Operaciones entre vectores
                read_bram_sel_next = 2'b10; // BRAM C
                case (rx_data)
                    8'h05: opcode_core_next = 3'd0; // sumVec
                    8'h06: opcode_core_next = 3'd1; // avgVec
                    8'h07: opcode_core_next = 3'd2; // manDist
                    8'h08: opcode_core_next = 3'd3; // dotProd
                    8'h09: opcode_core_next = 3'd4; // eucDist
                    default: opcode_core_next = 3'd0;
                endcase
            end
        end

        // Captura de la parte alta del dato
        if (load_high) begin
            temp_high_next = rx_data[2:0];
        end

        // Control del contador de direcciones
        if (addr_rst) begin
            addr_counter_next = 10'd0;
        end else if (addr_inc) begin
            addr_counter_next = addr_counter + 1'b1;
        end
    end

    assign write_data    = {temp_high, rx_data};
    assign write_address = addr_counter;
    assign wea_A = wea_gen & (~bram_sel);
    assign wea_B = wea_gen & bram_sel;
    assign ena_A = ena_gen & (~bram_sel);
    assign ena_B = ena_gen & bram_sel;

    FSM_RX_ctrl #(
        .N(N)
    ) fsm_inst (
        .clk(clk), 
        .rst(rst), 
        .rx_ready(rx_ready), 
        .rx_data(rx_data),
        .addr(addr_counter), 
        .wea(wea_gen), 
        .ena(ena_gen),
        .addr_rst(addr_rst), 
        .addr_inc(addr_inc), 
        .load_high(load_high),
        .capture_cmd(capture_cmd), 
        .read_start(read_start),
        .start_calc(start_calc)
    );
endmodule