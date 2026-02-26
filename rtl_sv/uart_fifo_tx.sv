
//====================================================
// Module: fifo_tx
// Description:
//   Transmit FIFO for UART
//   Buffers parallel data before transmission
//====================================================
module fifo_tx #(
    parameter DEPTH = 16,
    parameter WIDTH = 8
)(
    input  logic                 clk,
    input  logic                 rst,
    input  logic                 wr_en,
    input  logic                 rd_en,
    input  logic [WIDTH-1:0]     wr_data,
    output logic [WIDTH-1:0]     rd_data,
    output logic                 fifo_full,
    output logic                 fifo_empty
);

    localparam ADDR_W = $clog2(DEPTH);

    logic [WIDTH-1:0]  mem [DEPTH];
    logic [ADDR_W-1:0] wr_ptr;
    logic [ADDR_W-1:0] rd_ptr;
    logic [ADDR_W:0]   count;   // one bit wider: holds 0..DEPTH

    // ------------------------------------------------
    // Status flags — combinational
    // ------------------------------------------------
    assign fifo_full  = (count == DEPTH[ADDR_W:0]);
    assign fifo_empty = (count == '0);

   
    assign rd_data = (!fifo_empty) ? mem[rd_ptr] : '0;

    // ------------------------------------------------
    // Qualify operations for clean count update
    // ------------------------------------------------
    logic do_wr;
    logic do_rd;

    assign do_wr = wr_en && !fifo_full;
    assign do_rd = rd_en && !fifo_empty;

    // ------------------------------------------------
    // Synchronous write and pointer update
    // ------------------------------------------------
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
            count  <= '0;
        end
        else begin

            // Write
            if (do_wr) begin
                mem[wr_ptr] <= wr_data;
                wr_ptr      <= wr_ptr + 1;   // natural wrap (ADDR_W bits)
            end

            // Advance read pointer on rd_en
            if (do_rd) begin
                rd_ptr <= rd_ptr + 1;         // natural wrap
            end

           
            case ({do_wr, do_rd})
                2'b10:   count <= count + 1;
                2'b01:   count <= count - 1;
                default: count <= count;       // 2'b11 or 2'b00: no change
            endcase

        end
    end

endmodule