module pll_led #(
    parameter TARGET_COUNT = 1
) (
    input  wire clk_in,
    input  wire rst_n,
    output wire clk_out,
    output wire locked,
    output reg  led
);

    reg [31:0] counter;

    pll_sim_model pll_inst (
        .clk_in (clk_in),
        .rst_n  (rst_n),
        .clk_out(clk_out),
        .locked (locked)
    );

    // Start the LED counter only after the PLL model reports locked.
    always @(posedge clk_out or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0;
            led     <= 0;
        end else if (!locked) begin
            counter <= 0;
            led     <= 0;
        end else if (counter == TARGET_COUNT) begin
            counter <= 0;
            led     <= ~led;
        end else begin
            counter <= counter + 1'b1;
        end
    end

endmodule
