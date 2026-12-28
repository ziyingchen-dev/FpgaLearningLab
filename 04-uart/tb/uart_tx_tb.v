`timescale 1ns/1ps

module uart_tx_tb;

    localparam integer CLKS_PER_BIT = 4;
    localparam integer BIT_TIME = CLKS_PER_BIT * 10;

    reg clk;
    reg rst_n;
    reg tx_start;
    reg [7:0] tx_data;
    wire tx;
    wire busy;
    wire tx_done;
    reg [7:0] expected_data;
    integer bit_number;

    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .tx_start(tx_start),
        .tx_data (tx_data),
        .tx      (tx),
        .busy    (busy),
        .tx_done (tx_done)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("sim/uart_tx.vcd");
        $dumpvars(0, uart_tx_tb);

        clk          = 1'b0;
        rst_n        = 1'b0;
        tx_start     = 1'b0;
        tx_data      = 8'h00;
        expected_data = 8'hA5;

        #1;
        if (tx !== 1'b1 || busy !== 1'b0 || tx_done !== 1'b0) begin
            $display("ERROR: UART outputs are not in their reset/idle state");
            $finish;
        end

        #19;
        rst_n = 1'b1;
        @(negedge clk);
        tx_data  = expected_data;
        tx_start = 1'b1;
        @(negedge clk);
        tx_start = 1'b0;

        wait (tx === 1'b0);
        if (busy !== 1'b1) begin
            $display("ERROR: busy did not assert when transmission started");
            $finish;
        end

        #(BIT_TIME / 2);
        if (tx !== 1'b0) begin
            $display("ERROR: start bit was not low at its midpoint");
            $finish;
        end

        for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
            #BIT_TIME;
            if (tx !== expected_data[bit_number]) begin
                $display("ERROR: data bit %0d was %b, expected %b",
                         bit_number, tx, expected_data[bit_number]);
                $finish;
            end
        end

        #BIT_TIME;
        if (tx !== 1'b1) begin
            $display("ERROR: stop bit was not high");
            $finish;
        end

        #(BIT_TIME / 2 + 1);
        if (busy !== 1'b0 || tx_done !== 1'b1 || tx !== 1'b1) begin
            $display("ERROR: UART did not finish cleanly after the stop bit");
            $finish;
        end

        $display("PASS: UART transmitted 8N1 data correctly");
        $finish;
    end

endmodule
