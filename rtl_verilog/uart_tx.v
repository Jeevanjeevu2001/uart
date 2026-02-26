
//------------------------------------------------------------------------------
// UART Transmitter Module
//------------------------------------------------------------------------------
// Author: Jeevan J
// Description :
//   Serializes 8-bit parallel data for UART transmission (8N1 format).
//   Implements a simple FSM for start, data, and stop bit generation.
//
// Ports:
//   clk      : System clock
//   rst      : Synchronous reset (active high)
//   wr_en    : Write enable (start transmission)
//   enb      : Baud rate enable (one pulse per bit period)
//   data_in  : 8-bit parallel data to transmit
//   tx       : Serial data output
//   tx_busy  : Transmitter busy flag
//------------------------------------------------------------------------------
`timescale 1ns / 1ps
module uart_sender (
    input  wire        clk,
    input  wire        wr_en,
    input  wire        enb,
    input  wire        rst,
    input  wire [7:0]  data_in,
    output reg         tx,
    output wire        tx_busy
);

    // FSM state encoding
    localparam STATE_IDLE  = 2'b00;
    localparam STATE_START = 2'b01;
    localparam STATE_DATA  = 2'b10;
    localparam STATE_STOP  = 2'b11;

    reg [7:0] data;         // Data register
    reg [2:0] bitpos;       // Bit position counter
    reg [1:0] state;        // FSM state

    //----------------------------------------------------------------------------
    // UART TX FSM: Handles start, data, and stop bit transmission
    //----------------------------------------------------------------------------
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            tx      <= 1'b1;          // Idle line is high
            state   <= STATE_IDLE;
            bitpos  <= 3'b000;
            data    <= 8'h00;
        end else begin
            case (state)
                // --------------------------------------------------------------
                // IDLE: Wait for write enable
                // --------------------------------------------------------------
                STATE_IDLE: begin
                    tx <= 1'b1;
                    if (wr_en) begin
                        state   <= STATE_START;
                        data    <= data_in;
                        bitpos  <= 3'b000;
                    end
                end

                // --------------------------------------------------------------
                // START BIT: Transmit start bit (low)
                // --------------------------------------------------------------
                STATE_START: begin
                    if (enb) begin
                        tx    <= 1'b0;
                        state <= STATE_DATA;
                    end
                end

                // --------------------------------------------------------------
                // DATA BITS: Transmit 8 data bits, LSB first
                // --------------------------------------------------------------
                STATE_DATA: begin
                    if (enb) begin
                        tx <= data[bitpos];
                        if (bitpos == 3'b111)
                            state <= STATE_STOP;
                        else
                            bitpos <= bitpos + 1'b1;
                    end
                end

                // --------------------------------------------------------------
                // STOP BIT: Transmit stop bit (high)
                // --------------------------------------------------------------
                STATE_STOP: begin
                    if (enb) begin
                        tx    <= 1'b1;
                        state <= STATE_IDLE;
                    end
                end

                // Default: return to IDLE state (should not occur)
                default: begin
                    tx    <= 1'b1;
                    state <= STATE_IDLE;
                end
            endcase
        end
    end

    // Transmitter busy flag (high when not idle)
    assign tx_busy = (state != STATE_IDLE);

endmodule

