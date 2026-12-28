`timescale 1ns/1ps

module uart_rx_tb;

    localparam integer CLKS_PER_BIT = 4;
    localparam integer BIT_TIME = CLKS_PER_BIT * 10;

    reg clk;
    reg rst_n;
    reg rx;
    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_busy;
    wire rx_done;
    wire frame_error;
    reg [7:0] test_data;
    integer bit_number;

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx         (rx),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .rx_busy    (rx_busy),
        .rx_done    (rx_done),
        .frame_error(frame_error)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("sim/uart_rx.vcd");
        $dumpvars(0, uart_rx_tb);

        clk       = 1'b0;
        rst_n     = 1'b0;
        rx        = 1'b1;
        test_data = 8'hA5;

        #1;
        if (rx_busy !== 1'b0 || rx_done !== 1'b0 || frame_error !== 1'b0) begin
            $display("ERROR: UART RX outputs are not reset");
            $finish;
        end

        #19;
        rst_n = 1'b1;

        @(negedge clk);
        rx = 1'b0;
        #(BIT_TIME);

        for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
            rx = test_data[bit_number];
            #(BIT_TIME);
        end

        rx = 1'b1;

        wait (rx_done === 1'b1);
        #1;

        if (frame_error !== 1'b0) begin
            $display("ERROR: UART RX reported a frame error");
            $finish;
        end
        if (rx_done !== 1'b1 || rx_valid !== 1'b1) begin
            $display("ERROR: UART RX did not complete correctly");
            $finish;
        end
        if (rx_data !== test_data) begin
            $display("ERROR: RX data was %02h, expected %02h", rx_data, test_data);
            $finish;
        end

        $display("PASS: UART received 8N1 data correctly");
        $finish;
    end

endmodule
