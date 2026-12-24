`timescale 1ns / 1ps

module TX_logic #(
    parameter int N = 1024
)(
    input  logic        clk, rst, tx_busy, read_start, calc_done, is_scalar,
    input  logic [1:0]  read_bram_sel, 
    input  logic [10:0] data_bram_A,
    input  logic [10:0] data_bram_B,
    input  logic [11:0] data_bram_C,
    input  logic [31:0] scalar_data,
    
    output logic [9:0]  read_address,
    output logic        read_enable_A, read_enable_B, read_enable_C,
    output logic [7:0]  tx_data,
    output logic        tx_start,
    output logic        shift_pulse
);
    logic        read_enable, addr_rst, addr_inc, load_bram_data, select_byte, byte_cnt_rst, byte_cnt_inc, sel_scalar_out;
    assign shift_pulse = addr_inc;
    logic [9:0]  addr_counter;
    logic [11:0] data_reg;
    logic [1:0]  byte_cnt;
    
    logic [9:0]  addr_counter_next;
    logic [11:0] data_reg_next; 
    logic [1:0]  byte_cnt_next;
    
    logic [11:0] active_bram_data;
    always_comb begin
        case (read_bram_sel)
            2'b00: active_bram_data = {1'b0, data_bram_A}; // A (11 bits -> 12 bits)
            2'b01: active_bram_data = {1'b0, data_bram_B}; // B (11 bits -> 12 bits)
            2'b10: active_bram_data = data_bram_C;         // C (12 bits directo)
            default: active_bram_data = 12'd0;
        endcase
    end
    
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            addr_counter <= 10'd0;
            data_reg     <= 12'd0;
            byte_cnt     <= 2'd0;
        end else begin
            addr_counter <= addr_counter_next;
            data_reg     <= data_reg_next;
            byte_cnt     <= byte_cnt_next;
        end
    end
    
    always_comb begin
        // Asignación por defecto para retener el valor actual
        addr_counter_next = addr_counter;
        data_reg_next     = data_reg;
        byte_cnt_next     = byte_cnt;

        // Control del contador de direcciones (Prioridad al reset síncrono)
        if (addr_rst) begin
            addr_counter_next = 10'd0;
        end else if (addr_inc) begin
            addr_counter_next = addr_counter + 1'b1;
        end

        // Captura del dato proveniente del MUX de las memorias BRAM
        if (load_bram_data) begin
            data_reg_next = active_bram_data;
        end
        
        if (byte_cnt_rst) byte_cnt_next = 2'd0;
        else if (byte_cnt_inc) byte_cnt_next = byte_cnt + 1'b1;
        
    end

    assign read_address = addr_counter;
    assign read_enable_A = read_enable & (read_bram_sel == 2'b00);
    assign read_enable_B = read_enable & (read_bram_sel == 2'b01);
    assign read_enable_C = read_enable & (read_bram_sel == 2'b10);
    
    logic start_tx_sequence;
    assign start_tx_sequence = read_start | calc_done;
    
    logic [7:0] vectorial_byte, scalar_byte;
    assign vectorial_byte = (select_byte == 1'b0) ? {4'd0, data_reg[11:8]} : data_reg[7:0];
    
    always_comb begin
        case (byte_cnt)
            2'd0: scalar_byte = scalar_data[31:24];
            2'd1: scalar_byte = scalar_data[23:16];
            2'd2: scalar_byte = scalar_data[15:8];
            2'd3: scalar_byte = scalar_data[7:0];
        endcase
    end
    assign tx_data = sel_scalar_out ? scalar_byte : vectorial_byte;

    FSM_TX_ctrl #(
        .N(N)
    ) fsm_tx_inst (
        .clk            (clk), 
        .rst            (rst), 
        .read_start     (start_tx_sequence),
        .is_scalar      (is_scalar),       
        .tx_busy        (tx_busy),
        .addr           (addr_counter), 
        .byte_cnt       (byte_cnt),          
        .read_enable    (read_enable), 
        .addr_rst       (addr_rst),
        .addr_inc       (addr_inc), 
        .load_bram_data (load_bram_data),
        .select_byte    (select_byte), 
        .tx_start       (tx_start),
        .byte_cnt_rst   (byte_cnt_rst),      
        .byte_cnt_inc   (byte_cnt_inc),      
        .sel_scalar_out (sel_scalar_out)    
    );
endmodule