
//------------------------------------------------------------------------------
// UART Baud Rate Generator Module
//------------------------------------------------------------------------------
// Author: Jeevan J
// Clock      : 100 MHz
// Baud Rate  : 9600 bps
// Description:
//   Generates baud clock enable pulses for UART transmitter and receiver.
//   - enb_tx : Pulses once per bit period (TX)
//   - enb_rx : Pulses 16x faster for RX oversampling
//   Designed for 8N1 UART protocol. Uses system clock to derive baud timing.
//
// Ports:
//   clk      : System clock (e.g., 100 MHz)
//   rst      : Synchronous reset (active high)
//   enb_tx   : TX bit enable pulse (1 cycle per baud)
//   enb_rx   : RX oversampling enable pulse (16x baud)
//------------------------------------------------------------------------------
module baud_rate_generator (
    input  wire clk,      // System clock
    input  wire rst,      // Synchronous reset
    output reg  enb_tx,   // TX bit enable pulse
    output reg  enb_rx    // RX oversampling enable pulse
);


    // User-configurable parameters
    parameter clk_freq  = 100_000_000; // System clock frequency (Hz)
    parameter baud_rate = 9600;        // Desired UART baud rate

    // Derived constants (compile-time)
    localparam divisor_tx = clk_freq / baud_rate;         // TX bit period
    localparam divisor_rx = clk_freq / (16 * baud_rate);  // RX oversample period

    // Internal counters
    reg [13:0] counter_tx; // TX counter (enough for 10416 cycles)
    reg [9:0]  counter_rx; // RX counter (enough for 651 cycles)

    //----------------------------------------------------------------------------
    // TX Baud Clock Enable Generator
    //----------------------------------------------------------------------------
    // Generates a single-cycle pulse (enb_tx) once every 'divisor_tx' clock cycles.
    // This pulse tells UART TX FSM: "Time to send next bit"
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            counter_tx <= 14'd0;
            enb_tx     <= 1'b0;
        end else if (counter_tx == divisor_tx - 1) begin
            counter_tx <= 14'd0;
            enb_tx     <= 1'b1;   // Generate TX enable pulse
        end else begin
            counter_tx <= counter_tx + 1'b1;
            enb_tx     <= 1'b0;
        end
    end

    //----------------------------------------------------------------------------
    // RX Oversampled Clock Enable Generator
    //----------------------------------------------------------------------------
    // Generates a pulse (enb_rx) at 16x baud rate for oversampling
    // Used by UART receiver to sample at bit center and improve noise immunity
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            counter_rx <= 10'd0;
            enb_rx     <= 1'b0;
        end else if (counter_rx == divisor_rx - 1) begin
            counter_rx <= 10'd0;
            enb_rx     <= 1'b1;   // Generate RX enable pulse
        end else begin
            counter_rx <= counter_rx + 1'b1;
            enb_rx     <= 1'b0;
        end
    end

endmodule
