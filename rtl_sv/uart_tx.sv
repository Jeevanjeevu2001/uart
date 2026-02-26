
//====================================================
// Module: uart_tx
// Description:
//   UART Transmitter
//   Converts parallel data into serial UART frame.
//
// Frame Format:
//   | Start | Data[7:0] | Parity | Stop |
//   |   0   |  LSB->MSB|  Even  |  1   |
//
//====================================================
module uart_tx #(
    parameter PARITY_EN = 1
)(
    input  logic       clk,
    input  logic       rst,
    input  logic       tx_en,       // 1x baud clock enable
    input  logic       tx_start,    // 1-cycle pulse: begin transmission
    input  logic [7:0] tx_data,     // byte to transmit (latched on tx_start)
    output logic       tx,          // serial output line
    output logic       busy         // HIGH while frame in progress
);

    typedef enum logic [2:0] {
        IDLE, START, DATA, PARITY, STOP
    } state_t;

    state_t     state;
    logic [7:0] data_reg;
    logic [2:0] bit_cnt;
    logic       parity_bit;

    assign parity_bit = ^data_reg;  // even parity, stable for whole frame

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state    <= IDLE;
            tx       <= 1'b1;
            bit_cnt  <= 3'd0;
            data_reg <= 8'd0;
            busy     <= 1'b0;
        end
        else begin
            case (state)

                // ---- IDLE ----
                // NOT gated by tx_en — checks every clock so
                // a 1-cycle tx_start pulse is always caught.
                IDLE: begin
                    tx   <= 1'b1;
                    busy <= 1'b0;
                    if (tx_start) begin
                        data_reg <= tx_data;
                        bit_cnt  <= 3'd0;
                        busy     <= 1'b1;
                        state    <= START;
                    end
                end

                // ---- START ---- drive line LOW for 1 baud period
                START: begin
                    if (tx_en) begin
                        tx    <= 1'b0;
                        state <= DATA;
                    end
                end

                // ---- DATA ---- LSB first, sample at each baud tick
                DATA: begin
                    if (tx_en) begin
                        tx <= data_reg[bit_cnt];
                        if (bit_cnt == 3'd7) begin
                            state   <= PARITY_EN ? PARITY : STOP;
                            bit_cnt <= 3'd0;          // FIX 2: reset, not ++
                        end
                        else begin
                            bit_cnt <= bit_cnt + 1;
                        end
                    end
                end

                // ---- PARITY ---- one baud period (skipped if PARITY_EN=0)
                PARITY: begin
                    if (tx_en) begin
                        tx    <= parity_bit;
                        state <= STOP;
                    end
                end

                // ---- STOP ---- drive HIGH, notify caller, return to IDLE
                STOP: begin
                    if (tx_en) begin
                        tx    <= 1'b1;
                        busy  <= 1'b0;   // FIX 3: clear busy in STOP
                        state <= IDLE;
                    end
                end

                default: begin
                    state <= IDLE;
                    tx    <= 1'b1;
                end

            endcase
        end
    end

endmodule