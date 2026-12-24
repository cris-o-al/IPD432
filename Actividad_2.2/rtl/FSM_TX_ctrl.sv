`timescale 1ns / 1ps

module FSM_TX_ctrl #(
    parameter int N = 1024
)(
    input  logic clk,
    input  logic rst,
    input  logic read_start,      
    input  logic tx_busy,         
    input  logic [9:0] addr,   
    input  logic is_scalar,
    input  logic [1:0] byte_cnt,   
    
    // Señales de control hacia el Datapath
    output logic read_enable,     
    output logic addr_rst,        
    output logic addr_inc,        
    output logic load_bram_data,  
    output logic select_byte,     
    output logic tx_start,
    output logic byte_cnt_rst,         
    output logic byte_cnt_inc,
    output logic sel_scalar_out
    );

    typedef enum logic [3:0] {
        TX_IDLE         = 4'd0,
        TX_MEM_ADDR     = 4'd1, 
        TX_MEM_WAIT     = 4'd2, 
        TX_SEND_HIGH    = 4'd3,
        TX_WAIT_HIGH    = 4'd4,
        TX_SEND_LOW     = 4'd5,
        TX_WAIT_LOW     = 4'd6,
        TX_NEXT_WORD    = 4'd7,
        TX_SCALAR_SEND  = 4'd8,
        TX_SCALAR_WAIT  = 4'd9,
        TX_SCALAR_NEXT  = 4'd10
        
    } state_t;

    state_t CurrentState, NextState;

    // Registro de estado
    always_ff @(posedge clk or posedge rst) begin
        if (rst) CurrentState <= TX_IDLE;
        else     CurrentState <= NextState;
    end

    always_comb begin
        // Valores por defecto para evitar latches
        NextState      = CurrentState;
        read_enable    = 1'b0;
        addr_rst       = 1'b0;
        addr_inc       = 1'b0;
        load_bram_data = 1'b0;
        select_byte    = 1'b0;
        tx_start       = 1'b0;
        byte_cnt_rst   = 1'b0;
        byte_cnt_inc   = 1'b0;
        sel_scalar_out = 1'b0;

        case (CurrentState)
            TX_IDLE: begin
                addr_rst     = 1'b1;
                byte_cnt_rst = 1'b1;
                if (read_start) NextState = is_scalar ? TX_SCALAR_SEND : TX_MEM_ADDR;
            end

            TX_MEM_ADDR: begin
                read_enable = 1'b1;
                NextState = TX_MEM_WAIT;
            end

            TX_MEM_WAIT: begin
                read_enable    = 1'b1;
                load_bram_data = 1'b1;
                NextState = TX_SEND_HIGH;
            end

            TX_SEND_HIGH: begin
                read_enable = 1'b1;
                select_byte = 1'b0;
                tx_start    = 1'b1;
                NextState = TX_WAIT_HIGH;
            end

            TX_WAIT_HIGH: begin
                read_enable = 1'b1;
                select_byte = 1'b0;
                if (!tx_busy) NextState = TX_SEND_LOW;
            end

            TX_SEND_LOW: begin
                read_enable = 1'b1;
                select_byte = 1'b1;
                tx_start    = 1'b1;
                NextState = TX_WAIT_LOW;
            end

            TX_WAIT_LOW: begin
                read_enable = 1'b1;
                select_byte = 1'b1;
                if (!tx_busy) NextState = TX_NEXT_WORD;
            end

            TX_NEXT_WORD: begin
                addr_inc = 1'b1;
                if (addr < N - 1) NextState = TX_MEM_ADDR;
                else              NextState = TX_IDLE;
            end
            
            TX_SCALAR_SEND: begin
                sel_scalar_out = 1'b1;
                tx_start = 1'b1;
                NextState = TX_SCALAR_WAIT;
            end
            
            TX_SCALAR_WAIT: begin
                sel_scalar_out = 1'b1;
                if (!tx_busy) NextState = TX_SCALAR_NEXT;
            end
            TX_SCALAR_NEXT: begin
                byte_cnt_inc = 1'b1;
                NextState = (byte_cnt < 2'd3) ? TX_SCALAR_SEND : TX_IDLE;
            end
        endcase
    end

endmodule