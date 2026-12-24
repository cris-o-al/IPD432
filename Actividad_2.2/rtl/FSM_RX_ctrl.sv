`timescale 1ns / 1ps

module FSM_RX_ctrl #(
    parameter int N = 1024
)(
    input  logic clk, rst, rx_ready,
    input  logic [7:0] rx_data,
    input  logic [9:0] addr,
    output logic wea, ena, addr_rst, addr_inc,
    output logic load_high, capture_cmd, read_start, start_calc
);
    typedef enum logic [2:0] {
        IDLE        = 3'd0, 
        WAIT_HIGH   = 3'd1, 
        WAIT_LOW    = 3'd2,
        WRITE_BRAM  = 3'd3, 
        NEXT_ADDR   = 3'd4, 
        TRIGGER_READ= 3'd5,
        TRIGGER_CALC= 3'd6
    } state_t;
    
    state_t CurrentState, NextState;

    // Registro de estado
    always_ff @(posedge clk or posedge rst) begin
        if (rst) CurrentState <= IDLE;
        else     CurrentState <= NextState;
    end


    always_comb begin
        // Valores por defecto para evitar latches
        NextState   = CurrentState;
        wea         = 1'b0;
        ena         = 1'b0;
        addr_rst    = 1'b0;
        addr_inc    = 1'b0;
        load_high   = 1'b0;
        capture_cmd = 1'b0;
        read_start  = 1'b0;
        start_calc  = 1'b0;

        case (CurrentState)
            IDLE: begin
                addr_rst = 1'b1;
                if (rx_ready) begin
                    capture_cmd = 1'b1;
                    if (rx_data == 8'h01 || rx_data == 8'h02) NextState = WAIT_HIGH;
                    else if (rx_data == 8'h03 || rx_data == 8'h04) NextState = TRIGGER_READ;
                    else if (rx_data >= 8'h05 && rx_data <= 8'h09) NextState = TRIGGER_CALC;
                end
            end
            
            WAIT_HIGH: begin
                if (rx_ready) begin
                    load_high = 1'b1;
                    NextState = WAIT_LOW;
                end
            end
            
            WAIT_LOW: begin
                if (rx_ready) NextState = WRITE_BRAM;
            end
            
            WRITE_BRAM: begin
                wea = 1'b1;
                ena = 1'b1;
                NextState = NEXT_ADDR;
            end
            
            NEXT_ADDR: begin
                addr_inc = 1'b1;
                if (addr < N - 1) NextState = WAIT_HIGH;
                else              NextState = IDLE;
            end
            
            TRIGGER_READ: begin
                read_start = 1'b1;
                NextState = IDLE;
            end
            
            TRIGGER_CALC: begin
                start_calc = 1'b1;
                NextState = IDLE;
            end
        endcase
    end
    
endmodule