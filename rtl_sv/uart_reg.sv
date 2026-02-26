
//====================================================
// Module: uart_reg_block
// Description:
//   Memory-mapped register interface for UART IP
//   Provides CPU access to control and status
//====================================================
module uart_reg_block (
    input  logic        clk,
    input  logic        rst,

    input  logic        wr_en,
    input  logic        rd_en,
    input  logic [4:0]  addr,
    input  logic [31:0] wr_data,
    output logic [31:0] rd_data,

    output logic [15:0] baud_div,
    output logic        tx_enable,
    output logic        rx_enable,
    output logic        parity_enable,

    input  logic        tx_busy,
    input  logic        rx_valid,
    input  logic        fifo_tx_full,
    input  logic        fifo_rx_empty,
    input  logic        fifo_rx_full,
    input  logic        parity_err,
    input  logic        framing_err,
    input  logic        overrun_err,

    input  logic [7:0]  rx_read_data
);

    logic [31:0] BAUD_DIV_REG;
    logic [31:0] CONTROL_REG;

  
    logic rx_valid_latch;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_valid_latch <= 1'b0;
        end
        else begin
            if (rx_valid)
                rx_valid_latch <= 1'b1;         // set on incoming byte
            else if (rd_en && addr == 5'h10)
                rx_valid_latch <= 1'b0;         // clear on same posedge as read
        end
    end

  
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            BAUD_DIV_REG <= 32'd16;           // ← fast sim default
            CONTROL_REG  <= 32'h0000_0003;    // tx_enable + rx_enable
        end
        else if (wr_en) begin
            case (addr)
                5'h00: BAUD_DIV_REG <= wr_data;
                5'h04: CONTROL_REG  <= wr_data & 32'h0000_0007;
                default: ;
            endcase
        end
    end

    // ------------------------------------------------
    // STATUS — combinational
    // ------------------------------------------------
    logic [31:0] STATUS;

    always_comb begin
        STATUS    = 32'd0;
        STATUS[0] = tx_busy;
        STATUS[1] = rx_valid_latch;
        STATUS[2] = fifo_tx_full;
        STATUS[3] = fifo_rx_empty;
        STATUS[4] = parity_err;
        STATUS[5] = framing_err;
        STATUS[6] = overrun_err;
        STATUS[7] = fifo_rx_full;
    end

    // ------------------------------------------------
    // Read logic — combinational, pre-clock sampling
    // ------------------------------------------------
    always_comb begin
        rd_data = 32'd0;
        if (rd_en) begin
            case (addr)
                5'h00: rd_data = BAUD_DIV_REG;
                5'h04: rd_data = CONTROL_REG;
                5'h08: rd_data = STATUS;
                5'h10: rd_data = {24'd0, rx_read_data};
                default: rd_data = 32'd0;
            endcase
        end
    end

    // ------------------------------------------------
    // Control decode
    // ------------------------------------------------
    assign baud_div      = BAUD_DIV_REG[15:0];
    assign tx_enable     = CONTROL_REG[0];
    assign rx_enable     = CONTROL_REG[1];
    assign parity_enable = CONTROL_REG[2];

endmodule