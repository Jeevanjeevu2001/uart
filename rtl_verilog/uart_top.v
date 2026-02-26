
//------------------------------------------------------------------------------
// UART Top-Level Integration Module
//------------------------------------------------------------------------------
// Author: Jeevan J
// Description :
//   Integrates UART transmitter, receiver, and baud rate generator.
//   Provides a simple parallel interface for data input/output.
//   Suitable for 8N1 UART protocol.
//
// Ports:
//   clk      : System clock
//   rst      : Synchronous reset (active high)
//   data_in  : 8-bit parallel data to transmit
//   wr_en    : Write enable (start transmission)
//   rdy_clr  : Ready clear (acknowledge data read)
//   rdy      : Data ready flag (receiver)
//   busy     : Transmitter busy flag
//   data_out : Received 8-bit data
//------------------------------------------------------------------------------
module uart_top (
    input  wire        rst,
    input  wire        clk,
    input  wire [7:0]  data_in,
    input  wire        wr_en,
    input  wire        rdy_clr,
    output wire        rdy,
    output wire        busy,
    output wire [7:0]  data_out
);


    wire rx_clk_en;   // RX oversampling clock enable
    wire tx_clk_en;   // TX baud clock enable
    wire tx_temp;     // Internal TX line


    // Baud rate generator: produces TX and RX clock enables
    baud_rate_generator bg (
        .clk(clk),
        .rst(rst),
        .enb_tx(tx_clk_en),
        .enb_rx(rx_clk_en)
    );


    // UART transmitter instance
    uart_sender us (
        .clk(clk),
        .wr_en(wr_en),
        .enb(tx_clk_en),
        .rst(rst),
        .data_in(data_in),
        .tx(tx_temp),
        .tx_busy(busy)
    );


    // UART receiver instance
    uart_reciever ur (
        .clk(clk),
        .rst(rst),
        .rx(tx_temp),
        .rdy_clr(rdy_clr),
        .clken(rx_clk_en),
        .rdy(rdy),
        .data_out(data_out)
    );


endmodule


