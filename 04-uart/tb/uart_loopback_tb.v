`timescale 1ns/1ps

module uart_loopback_tb;

    localparam integer CLKS_PER_BIT = 4;

    reg clk;
    reg rst_n;
    reg tx_start;
    reg [7:0] tx_data;
    wire tx;
    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_busy;
    wire rx_done;
    wire frame_error;
    wire tx_busy;
    wire tx_done;

    uart_loopback #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .tx_start   (tx_start),
        .tx_data    (tx_data),
        .tx         (tx),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .rx_busy    (rx_busy),
        .rx_done    (rx_done),
        .frame_error(frame_error),
        .tx_busy    (tx_busy),
        .tx_done    (tx_done)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("sim/uart_loopback.vcd");
        $dumpvars(0, uart_loopback_tb);

        clk      = 1'b0;
        rst_n    = 1'b0;
        tx_start = 1'b0;
        tx_data  = 8'hA5;

        #1;
        if (tx !== 1'b1 || tx_busy !== 1'b0 || rx_busy !== 1'b0) begin
            $display("ERROR: UART loopback is not in reset/idle state");
            $finish;
        end

        #19;
        rst_n = 1'b1;

        @(negedge clk);
        tx_start = 1'b1;
        @(negedge clk);
        tx_start = 1'b0;

        wait (rx_done === 1'b1);
        #1;

        if (frame_error !== 1'b0) begin
            $display("ERROR: UART loopback reported a frame error");
            $finish;
        end
        if (rx_valid !== 1'b1) begin
            $display("ERROR: UART loopback did not validate received data");
            $finish;
        end
        if (rx_data !== tx_data) begin
            $display("ERROR: loopback RX data was %02h, expected %02h", rx_data, tx_data);
            $finish;
        end

        $display("PASS: UART loopback transmitted and received 8'hA5");
        $finish;
    end

endmodule
