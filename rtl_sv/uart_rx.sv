
//====================================================
// Module: uart_rx
// Description:
//   UART Receiver with oversampling
//   Converts serial UART stream into parallel data.
//
// Frame Format:
//   | Start | Data[7:0] | Parity | Stop |
//   |   0   |  LSB->MSB|  Even  |  1   |
//
// Oversampling: 16x baud
//====================================================
module uart_rx #(
    parameter PARITY_EN = 1   // 1 = enable parity checking
)(
    input  logic        clk,
    input  logic        rst,
    input  logic        rx,          // raw serial input (async)
    input  logic        rx_en,       // 16x baud clock enable
    output logic [7:0]  rx_data,     // received byte (valid when rx_valid = 1)
    output logic        rx_valid,    // pulses HIGH for one baud period when byte ready
    output logic        parity_err,  // HIGH if received parity bit does not match
    output logic        framing_err  // HIGH if stop bit is not 1
);

    // ------------------------------------------------
    
    // Eliminates metastability before rx reaches the FSM
    // ------------------------------------------------
    logic rx_s1, rx_sync;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_s1   <= 1'b1;   // idle line is HIGH
            rx_sync <= 1'b1;
        end
        else begin
            rx_s1   <= rx;        // stage 1 — may be metastable
            rx_sync <= rx_s1;     // stage 2 — stable, fed to FSM
        end
    end

    // ------------------------------------------------
    // FSM state encoding
   
    // ------------------------------------------------
    typedef enum logic [2:0] {
        RX_IDLE,
        RX_START,
        RX_DATA,
        RX_PARITY,   
        RX_STOP
    } state_t;

    state_t state;

    // ------------------------------------------------
    // Internal registers
    // ------------------------------------------------
    logic [3:0] sample_cnt;        // 0–15 oversampling counter
    logic [2:0] bit_cnt;           // 0–7 data bit counter
    logic [7:0] shift_reg;         // accumulates received bits
    logic       parity_calc;       // running even parity of shift_reg
    logic       rx_parity_captured; 

    // Even parity — XOR of all 8 received bits
    assign parity_calc = ^shift_reg;

    // ------------------------------------------------
    // FSM — advances only on 16x baud clock enable ticks
    // ------------------------------------------------
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state               <= RX_IDLE;
            sample_cnt          <= 4'd0;
            bit_cnt             <= 3'd0;
            shift_reg           <= 8'd0;
            rx_data             <= 8'd0;
            rx_valid            <= 1'b0;
            parity_err          <= 1'b0;
            framing_err         <= 1'b0;
            rx_parity_captured  <= 1'b0;
        end
        else if (rx_en) begin
            
            rx_valid <= 1'b0;

            case (state)

               
                RX_IDLE: begin
                    sample_cnt <= 4'd0;
                    if (rx_sync == 1'b0) begin   // falling edge detected
                        state <= RX_START;
                    end
                end


                RX_START: begin
                    sample_cnt <= sample_cnt + 1;
                    if (sample_cnt == 4'd7) begin
                        if (rx_sync == 1'b0) begin
                            // Valid start bit confirmed — sync achieved
                            sample_cnt <= 4'd0;
                            bit_cnt    <= 3'd0;
                            state      <= RX_DATA;
                        end
                        else begin
                            // False start (glitch) — discard and return
                            state <= RX_IDLE;
                        end
                    end
                end

                // -------- DATA --------
                // Sample each bit at tick 15 (midpoint of each
                // baud period, 8 ticks after the previous sample).
                // Bits arrive LSB first per UART standard.
                RX_DATA: begin
                    sample_cnt <= sample_cnt + 1;
                    if (sample_cnt == 4'd15) begin
                        shift_reg[bit_cnt] <= rx_sync;   // sample at midpoint
                        sample_cnt         <= 4'd0;
                        if (bit_cnt == 3'd7) begin
                           
                            state   <= (PARITY_EN) ? RX_PARITY : RX_STOP;
                            bit_cnt <= 3'd0;
                        end
                        else begin
                            bit_cnt <= bit_cnt + 1;
                        end
                    end
                end

                RX_PARITY: begin
                    sample_cnt <= sample_cnt + 1;
                    if (sample_cnt == 4'd15) begin
                        rx_parity_captured <= rx_sync;   // capture parity bit
                        sample_cnt         <= 4'd0;
                        state              <= RX_STOP;
                    end
                end

                RX_STOP: begin
                    sample_cnt <= sample_cnt + 1;
                    if (sample_cnt == 4'd15) begin

                        // --- Framing check ---
                        // Stop bit must be HIGH. If LOW, frame is corrupt.
                        if (rx_sync != 1'b1) begin
                            framing_err <= 1'b1;
                        end
                        else begin
                            framing_err <= 1'b0;
                        end

                      
                        if (PARITY_EN) begin
                            if (parity_calc != rx_parity_captured) begin
                                parity_err <= 1'b1;
                            end
                            else begin
                                parity_err <= 1'b0;
                            end
                        end

                       
                        if (rx_sync == 1'b1 &&
                            (!PARITY_EN || (parity_calc == rx_parity_captured)))
                        begin
                            rx_data  <= shift_reg;
                            rx_valid <= 1'b1;   // one rx_en tick wide
                        end

                        sample_cnt <= 4'd0;
                        state      <= RX_IDLE;
                    end
                end

                default: begin
                    state <= RX_IDLE;
                end

            endcase
        end
    end

endmodule