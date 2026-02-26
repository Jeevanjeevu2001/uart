
//------------------------------------------------------------------------------
// UART Receiver Module
//------------------------------------------------------------------------------
// Author: Jeevan J
// Description :
//   Receives serial data using 16x oversampling, reconstructs 8-bit data bytes.
//   Implements a simple FSM for start, data, and stop bit detection.
//   Suitable for 8N1 UART protocol.
//
// Ports:
//   clk      : System clock
//   rst      : Synchronous reset (active high)
//   rx       : Serial data input
//   rdy_clr  : Ready clear (acknowledge data read)
//   clken    : 16x baud rate enable (oversampling clock)
//   rdy      : Data ready flag (1 when new byte received)
//   data_out : Received 8-bit data
//------------------------------------------------------------------------------
module uart_reciever (
    input  wire        clk,
    input  wire        rst,
    input  wire        rx,
    input  wire        rdy_clr,
    input  wire        clken,      // 16x baud enable
    output reg         rdy,
    output reg  [7:0]  data_out
);


    // FSM state encoding
    localparam RX_STATE_START = 2'b00;
    localparam RX_STATE_DATA  = 2'b01;
    localparam RX_STATE_STOP  = 2'b10;

    reg [1:0]  state;      // FSM state
    reg [3:0]  sample;     // Oversample counter (0-15)
    reg [3:0]  index;      // Bit index (0-7)
    reg [7:0]  temp;       // Temporary data storage

    //----------------------------------------------------------------------------
    // UART RX FSM: Handles start, data, and stop bit detection
    //----------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            // Synchronous reset: clear all state
            state     <= RX_STATE_START;
            sample    <= 4'd0;
            index     <= 4'd0;
            temp      <= 8'd0;
            data_out  <= 8'd0;
            rdy       <= 1'b0;
        end else begin
            // Clear ready flag when acknowledged
            if (rdy_clr)
                rdy <= 1'b0;

            if (clken) begin
                case (state)
                    // ----------------------------------------------------------
                    // START BIT: Wait for falling edge (start bit)
                    // ----------------------------------------------------------
                    RX_STATE_START: begin
                        if (!rx) begin
                            sample <= sample + 1'b1;
                            if (sample == 4'd15) begin
                                sample <= 4'd0;
                                index  <= 4'd0;
                                state  <= RX_STATE_DATA;
                            end
                        end else begin
                            sample <= 4'd0; // Wait for valid start bit
                        end
                    end


                    // ----------------------------------------------------------
                    // DATA BITS: Sample each bit in the middle (8th sample)
                    // ----------------------------------------------------------
                    RX_STATE_DATA: begin
                        sample <= sample + 1'b1;
                        if (sample == 4'd8) begin
                            temp[index] <= rx; // Sample at bit center
                            index <= index + 1'b1;
                        end
                        if ((index == 4'd8) && (sample == 4'd15)) begin
                            state  <= RX_STATE_STOP;
                            sample <= 4'd0;
                        end
                    end


                    // ----------------------------------------------------------
                    // STOP BIT: Wait for stop bit duration, then output data
                    // ----------------------------------------------------------
                    RX_STATE_STOP: begin
                        sample <= sample + 1'b1;
                        if (sample == 4'd15) begin
                            data_out <= temp;
                            rdy      <= 1'b1;
                            state    <= RX_STATE_START;
                            sample   <= 4'd0;
                        end
                    end


                    // Default: return to START state (should not occur)
                    default: state <= RX_STATE_START;
                endcase
            end
        end
    end

endmodule
