//====================================================
// Module: baud_rate_gen
// Description:
//   Generates baud-rate enable pulses for UART TX and RX.
//   TX enable  : 1 pulse per bit time
//   RX enable  : 16 pulses per bit time (oversampling)
//
// Author: Jeevan J
//====================================================

module baud_rate_gen (
    input  logic        clk,
    input  logic        rst,
    input  logic [15:0] tx_div,   // TX divisor  = CLK_FREQ / BAUD_RATE
    input  logic [15:0] rx_div,   // RX divisor  = CLK_FREQ / (16 * BAUD_RATE)
    output logic        tx_en,    // 1x  baud enable pulse (1 cycle wide)
    output logic        rx_en     // 16x baud enable pulse (1 cycle wide)
);

    // ------------------------------------------------
    // Counters — wide enough for any realistic divisor
    // ------------------------------------------------
    logic [15:0] tx_cnt;
    logic [15:0] rx_cnt;

    // ------------------------------------------------
    // TX Baud Generator (1x)
    // ------------------------------------------------
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            tx_cnt <= 16'd0;
            tx_en  <= 1'b0;
        end
        else if (tx_cnt >= tx_div - 1) begin   
            tx_cnt <= 16'd0;
            tx_en  <= 1'b1;  
        end
        else begin
            tx_cnt <= tx_cnt + 1;
            tx_en  <= 1'b0;
        end
    end

    // ------------------------------------------------
    // RX Baud Generator (16x oversampling)
    // ------------------------------------------------
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_cnt <= 16'd0;
            rx_en  <= 1'b0;
        end
        else if (rx_cnt >= rx_div - 1) begin   
            rx_cnt <= 16'd0;
            rx_en  <= 1'b1;   
        end
        else begin
            rx_cnt <= rx_cnt + 1;
            rx_en  <= 1'b0;
        end
    end

endmodule