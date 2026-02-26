
//====================================================
// Module: uart_top
// Description:
//   Top-level UART IP core
//   Integrates:
//     - Register block
//     - Baud rate generator
//     - TX FIFO + UART TX
//     - UART RX + RX FIFO
//
// This module represents a complete
// memory-mapped UART IP for SoC use.
//====================================================
//====================================================
// Module: uart_top
// Description: Top-level UART IP core
//
// Register Map:
//   0x00  BAUD_DIV  R/W  [15:0] baud clock divisor
//   0x04  CONTROL   R/W  [0]=tx_en [1]=rx_en [2]=parity_en
//   0x08  STATUS    R    [0]=tx_busy  [1]=rx_valid_latch
//                        [2]=fifo_tx_full  [3]=fifo_rx_empty
//                        [4]=parity_err    [5]=framing_err
//                        [6]=overrun_err   [7]=fifo_rx_full
//   0x0C  TX_DATA   W    write byte into TX FIFO
//   0x10  RX_DATA   R    read byte from RX FIFO
//====================================================
module uart_top (
    input  logic        clk,
    input  logic        rst,

    // CPU bus (APB-lite)
    input  logic        wr_en,
    input  logic        rd_en,
    input  logic [4:0]  addr,
    input  logic [31:0] wr_data,
    output logic [31:0] rd_data,

    // UART pins
    output logic        tx,
    input  logic        rx
);

    // ------------------------------------------------
    // Control (reg block → submodules)
    // ------------------------------------------------
    logic [15:0] baud_div;
    logic        tx_enable;
    logic        rx_enable;
    logic        parity_enable;

    // ------------------------------------------------
    // Baud clock enables
    // ------------------------------------------------
    logic tx_clk_en;
    logic rx_clk_en;

    // ------------------------------------------------
    // TX datapath
    // ------------------------------------------------
    logic [7:0] tx_fifo_data;
    logic       fifo_tx_full;
    logic       fifo_tx_empty;
    logic       tx_busy;
    logic       tx_fifo_rd_en;
    logic       tx_start;

    // ------------------------------------------------
    // RX datapath
    // ------------------------------------------------
    logic [7:0] rx_fifo_data;
    logic [7:0] rx_read_data;
    logic       fifo_rx_full;
    logic       fifo_rx_empty;
    logic       rx_valid;
    logic       parity_err;
    logic       framing_err;
    logic       overrun_err;

    // ========================================================
    // Register Block
    // ========================================================
    uart_reg_block u_reg (
        .clk           (clk),
        .rst           (rst),
        .wr_en         (wr_en),
        .rd_en         (rd_en),
        .addr          (addr),
        .wr_data       (wr_data),
        .rd_data       (rd_data),
        .baud_div      (baud_div),
        .tx_enable     (tx_enable),
        .rx_enable     (rx_enable),
        .parity_enable (parity_enable),
        .tx_busy       (tx_busy),
        .rx_valid      (rx_valid),
        .fifo_tx_full  (fifo_tx_full),
        .fifo_rx_empty (fifo_rx_empty),
        .fifo_rx_full  (fifo_rx_full),
        .parity_err    (parity_err),
        .framing_err   (framing_err),
        .overrun_err   (overrun_err),
        .rx_read_data  (rx_read_data)
    );

    // ========================================================
    // Baud Rate Generator
    // tx_div = baud_div     → 1x  baud enable
    // rx_div = baud_div>>4  → 16x baud enable (oversampling)
    // ========================================================
    baud_rate_gen u_baud (
        .clk    (clk),
        .rst    (rst),
        .tx_div (baud_div),
        .rx_div (baud_div >> 4),
        .tx_en  (tx_clk_en),
        .rx_en  (rx_clk_en)
    );

    // ========================================================
    // TX FIFO
    //
    // rd_en fires on the baud tick when:
    //   - TX is enabled in CONTROL register
    //   - FIFO has at least one byte
    //   - uart_tx is not mid-frame
    // ========================================================
    assign tx_fifo_rd_en = tx_clk_en      &&
                           tx_enable      &&
                           !fifo_tx_empty &&
                           !tx_busy;

    fifo_tx u_fifo_tx (
        .clk        (clk),
        .rst        (rst),
        .wr_en      (wr_en && (addr == 5'h0C)),
        .rd_en      (tx_fifo_rd_en),
        .wr_data    (wr_data[7:0]),
        .rd_data    (tx_fifo_data),
        .fifo_full  (fifo_tx_full),
        .fifo_empty (fifo_tx_empty)
    );

    // --------------------------------------------------------
    // tx_start — COMBINATIONAL, same cycle as tx_fifo_rd_en
    //
    // fifo_tx uses ASYNC (combinational) read:
    //   tx_fifo_data = mem[rd_ptr]  valid immediately when rd_en=1
    //   rd_ptr advances on the NEXT posedge after rd_en
    //
    // Therefore tx_start must fire the SAME cycle as tx_fifo_rd_en
    // so uart_tx latches tx_fifo_data while it still points at the
    // correct entry. If tx_start were registered (delayed 1 cycle),
    // rd_ptr would have already advanced and uart_tx would latch
    // the NEXT (wrong) entry.
    //
    // uart_tx IDLE state runs every clock (not gated by tx_en)
    // so it always catches this combinational pulse.
    // --------------------------------------------------------
    assign tx_start = tx_fifo_rd_en;

    // ========================================================
    // UART TX
    // ========================================================
    uart_tx #(
        .PARITY_EN (1)
    ) u_tx (
        .clk      (clk),
        .rst      (rst),
        .tx_en    (tx_clk_en),
        .tx_start (tx_start),
        .tx_data  (tx_fifo_data),
        .tx       (tx),
        .busy     (tx_busy)
    );

    // ========================================================
    // UART RX
    // ========================================================
    uart_rx #(
        .PARITY_EN (1)
    ) u_rx (
        .clk         (clk),
        .rst         (rst),
        .rx          (rx),
        .rx_en       (rx_clk_en && rx_enable),
        .rx_data     (rx_fifo_data),
        .rx_valid    (rx_valid),
        .parity_err  (parity_err),
        .framing_err (framing_err)
    );

    // ========================================================
    // RX FIFO
    // wr_en  = rx_valid pulse from uart_rx
    // rd_en  = CPU reads address 0x10
    // ========================================================
    fifo_rx u_fifo_rx (
        .clk           (clk),
        .rst           (rst),
        .wr_en         (rx_valid),
        .rd_en         (rd_en && (addr == 5'h10)),
        .wr_data       (rx_fifo_data),
        .rd_data       (rx_read_data),
        .fifo_full     (fifo_rx_full),
        .fifo_empty    (fifo_rx_empty),
        .overrun_error (overrun_err)
    );

endmodule