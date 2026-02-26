`timescale 1ns/1ps

//  add include according to the name

module uart_tb;

    // ------------------------------------------------
    // Clock and Reset
    // ------------------------------------------------
    logic clk;
    logic rst;

    // ------------------------------------------------
    // DUT Signals
    // ------------------------------------------------
    logic        tx;
    logic        rx;
    logic        wr_en;
    logic        rd_en;
    logic [4:0]  addr;
    logic [31:0] wr_data;
    logic [31:0] rd_data;

    // Clock: 100 MHz
    initial clk = 1'b0;
    always  #5 clk = ~clk;

    // ------------------------------------------------
    // DUT Instantiation
    // ------------------------------------------------
    uart_top dut (
        .clk    (clk),
        .rst    (rst),
        .wr_en  (wr_en),
        .rd_en  (rd_en),
        .addr   (addr),
        .wr_data(wr_data),
        .rd_data(rd_data),
        .tx     (tx),
        .rx     (rx)
    );

    // Loopback: TX wired directly to RX
    assign rx = tx;

    // ------------------------------------------------
    // Test counters and vectors
    // ------------------------------------------------
    int  pass_count = 0;
    int  fail_count = 0;
    byte test_vec [0:9];

    // baud_div=16 → frame=176 clocks, 5000 is plenty
    localparam int TIMEOUT_CYCLES = 5_000;

    // ------------------------------------------------
    // bus_idle: deassert all bus signals
    // ------------------------------------------------
    task bus_idle();
        wr_en   = 1'b0;
        rd_en   = 1'b0;
        addr    = 5'h00;
        wr_data = 32'd0;
    endtask

    // ------------------------------------------------
    // bus_read: async-read protocol
    //   1. Assert rd_en + addr
    //   2. Wait #1 for combinational logic to settle
    //   3. Sample rd_data BEFORE clock edge (valid here)
    //   4. Clock once to advance any internal pointers
    //   5. Deassert
    // ------------------------------------------------
    task automatic bus_read(input  logic [4:0]  a,
                            output logic [31:0] data);
        rd_en = 1'b1;
        addr  = a;
        #1;
        data  = rd_data;
        @(posedge clk);
        bus_idle();
    endtask

    // ------------------------------------------------
    // apply_reset
    // ------------------------------------------------
    task apply_reset();
        rst = 1'b1;
        bus_idle();
        repeat (10) @(posedge clk);
        rst = 1'b0;
        @(posedge clk);
        $display("[TB] Reset deasserted at time %0t", $time);
    endtask

    // ------------------------------------------------
    // write_tx: poll STATUS[2] (fifo_tx_full) then write
    // ------------------------------------------------
    task write_tx(input byte data);
        int          watchdog;
        logic [31:0] sv;
        begin
            watchdog = 0;
            do begin
                bus_read(5'h08, sv);
                if (++watchdog >= TIMEOUT_CYCLES) begin
                    $display("[TIMEOUT] write_tx 0x%02h", data);
                    fail_count++;
                    return;
                end
            end while (sv[2]);          // STATUS[2] = fifo_tx_full

            wr_en   = 1'b1;
            addr    = 5'h0C;            // TX_DATA
            wr_data = {24'b0, data};
            @(posedge clk);
            bus_idle();
            $display("[TB] TX Write: 0x%02h at time %0t", data, $time);
        end
    endtask

    // ------------------------------------------------
    // monitor_rx: poll STATUS[1] (rx_valid_latch),
    //             then read RX_DATA
    // ------------------------------------------------
    task monitor_rx(input byte expected);
        int          watchdog;
        logic [31:0] sv, rv;
        byte         received;
        begin
            watchdog = 0;
            do begin
                bus_read(5'h08, sv);
                if (++watchdog >= TIMEOUT_CYCLES) begin
                    $display("[TIMEOUT] monitor_rx expected 0x%02h", expected);
                    fail_count++;
                    return;
                end
            end while (!sv[1]);         // STATUS[1] = rx_valid_latch

            bus_read(5'h10, rv);        // RX_DATA — clears latch on posedge
            received = rv[7:0];

            if (received == expected) begin
                $display("[PASS] RX = 0x%02h  Expected = 0x%02h", received, expected);
                pass_count++;
            end else begin
                $display("[FAIL] RX = 0x%02h  Expected = 0x%02h", received, expected);
                fail_count++;
            end
        end
    endtask

    // ------------------------------------------------
    // burst_test: write all 10, then read all 10
    // ------------------------------------------------
    task burst_test();
        $display("\n[TB] ---- Burst Test ----");
        for (int i = 0; i < 10; i++) write_tx(test_vec[i]);
        for (int i = 0; i < 10; i++) monitor_rx(test_vec[i]);
        $display("[TB] ---- Burst Test Complete ----\n");
    endtask

    // ------------------------------------------------
    // overrun_test: write 17 bytes back-to-back into
    // depth-16 fifo_tx. At baud_div=16, 17 writes in
    // 17 clocks complete before the first baud tick
    // (cycle 16) can drain any entry, so fifo_tx fills
    // and STATUS[2] (fifo_tx_full) goes HIGH.
    // ------------------------------------------------
    task overrun_test();
        logic [31:0] sv;
        $display("\n[TB] ---- Overrun Test ----");

        repeat (17) begin
            wr_en   = 1'b1;
            addr    = 5'h0C;
            wr_data = 32'hA5A5A5A5;
            @(posedge clk);
        end
        bus_idle();

        // Read STATUS immediately
        bus_read(5'h08, sv);
        if (sv[2]) begin                // STATUS[2] = fifo_tx_full
            $display("[PASS] TX FIFO full detected (STATUS[2]=1)");
            pass_count++;
        end else begin
            $display("[FAIL] TX FIFO full NOT detected (STATUS[2]=0)");
            fail_count++;
        end
        $display("[TB] ---- Overrun Test Complete ----\n");
    endtask

    // ------------------------------------------------
    // Main test sequence
    // ------------------------------------------------
    initial begin
        bus_idle();

        test_vec[0] = 8'h11;
        test_vec[1] = 8'h22;
        test_vec[2] = 8'h33;
        test_vec[3] = 8'h44;
        test_vec[4] = 8'h55;
        test_vec[5] = 8'hAA;
        test_vec[6] = 8'hBB;
        test_vec[7] = 8'hCC;
        test_vec[8] = 8'hFF;
        test_vec[9] = 8'h00;

        apply_reset();

        // Test 1: Sequential
        $display("\n[TB] ---- Sequential Test ----");
        for (int i = 0; i < 10; i++) begin
            write_tx(test_vec[i]);
            monitor_rx(test_vec[i]);
        end
        $display("[TB] ---- Sequential Test Complete ----");

        // Test 2: Burst
        burst_test();

        // Test 3: Overrun
        overrun_test();

        // Final report
        $display("\n==============================");
        $display("       UART TEST REPORT       ");
        $display("==============================");
        $display("  PASS = %0d", pass_count);
        $display("  FAIL = %0d", fail_count);
        $display("==============================");
        if (fail_count == 0)
            $display("  ALL TESTS PASSED");
        else
            $display("  SOME TESTS FAILED");
        $display("==============================\n");

        #100;
        $finish;
    end

    // Global timeout: 1 ms is plenty at baud_div=16
    initial begin
        #1_000_000;
        $display("[TB] GLOBAL TIMEOUT");
        $finish;
    end

    initial begin
        $dumpfile("uart_tb.vcd");
        $dumpvars(0, uart_tb);
    end

endmodule