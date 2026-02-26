
//------------------------------------------------------------------------------
// UART Top-Level Testbench
//------------------------------------------------------------------------------
// Author: Jeevan J
// Description :
//   Testbench for UART top-level module. Stimulates UART TX and RX, checks data
//   loopback, and prints received data to the console. Generates VCD waveform.
//------------------------------------------------------------------------------
`timescale 1ns/1ps
`include "uart_rx.v"
`include "uart_tx.v"
`include "uart_top.v"
`include "baud_rate_gen.v"

module uart_top_tb;

    reg clk, rst;
    reg [7:0] data_in;
    reg wr_en;
    reg rdy_clr;

    wire rdy;
    wire [7:0] dout;
    wire busy;

    // Instantiate DUT (Device Under Test)
    uart_top dut (
        .rst(rst),
        .data_in(data_in),
        .wr_en(wr_en),
        .clk(clk),
        .rdy_clr(rdy_clr),
        .rdy(rdy),
        .busy(busy),
        .data_out(dout)
    );

    // Clock generation: 100 MHz
    initial clk = 0;
    always #5 clk = ~clk;

    // VCD waveform dump
    initial begin
        $dumpfile("uart_tb.vcd");
        $dumpvars(0, uart_top_tb);
    end

    // Testbench initialization
    initial begin
        rst = 0;
        wr_en = 0;
        data_in = 0;
        rdy_clr = 0;
    end

    // Task: Send a byte via UART
    task send_byte(input [7:0] din);
    begin
        @(negedge clk);
        data_in = din;
        wr_en = 1'b1;
        @(negedge clk);
        wr_en = 1'b0;
    end
    endtask

    // Task: Clear ready flag
    task clear_ready;
    begin
        @(negedge clk);
        rdy_clr = 1'b1;
        @(negedge clk);
        rdy_clr = 1'b0;
    end
    endtask

    // Main test sequence
    initial begin
        // Apply reset for a few cycles
        repeat(3) @(negedge clk);
        rst = 1'b1;
        repeat(3) @(negedge clk);
        rst = 1'b0;

        // Wait for system to stabilize
        repeat(10) @(negedge clk);

        // Send first byte
        send_byte(8'h41);   // 'A'
        wait(!busy);
        wait(rdy);
        $display("Received data = %h (ASCII = %c)", dout, dout);
        clear_ready;

        // Send second byte
        send_byte(8'h55);
        wait(!busy);
        wait(rdy);
        $display("Received data = %h", dout);
        clear_ready;

        #1000;
        $finish;
    end

endmodule
