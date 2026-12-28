module uart_loopback #(
    parameter integer CLKS_PER_BIT = 4
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output wire       tx,
    output wire [7:0] rx_data,
    output wire       rx_valid,
    output wire       rx_busy,
    output wire       rx_done,
    output wire       frame_error,
    output wire       tx_busy,
    output wire       tx_done
);

    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) tx_inst (
        .clk     (clk),
        .rst_n   (rst_n),
        .tx_start(tx_start),
        .tx_data (tx_data),
        .tx      (tx),
        .busy    (tx_busy),
        .tx_done (tx_done)
    );

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) rx_inst (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx         (tx),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .rx_busy    (rx_busy),
        .rx_done    (rx_done),
        .frame_error(frame_error)
    );

endmodule
