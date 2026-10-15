`timescale 1ns/1ps

module pll_led_tb;

    reg clk_in;
    reg rst_n;
    wire clk_out;
    wire locked;
    wire led;
    integer first_rise;
    integer second_rise;

    pll_led #(
        .TARGET_COUNT(1)
    ) dut (
        .clk_in (clk_in),
        .rst_n  (rst_n),
        .clk_out(clk_out),
        .locked (locked),
        .led    (led)
    );

    always #5 clk_in = ~clk_in;

    initial begin
        $dumpfile("sim/pll_led.vcd");
        $dumpvars(0, pll_led_tb);

        clk_in = 1'b0;
        rst_n  = 1'b1;

        #1;
        rst_n = 1'b0;
        #1;
        if (locked !== 1'b0 || clk_out !== 1'b0 || led !== 1'b0) begin
            $display("ERROR: PLL outputs are not reset");
            $finish;
        end

        #10;
        rst_n = 1'b1;

        repeat (2) @(posedge clk_in);
        #1;
        if (locked !== 1'b0 || led !== 1'b0) begin
            $display("ERROR: PLL locked or LED started before three input clocks");
            $finish;
        end

        @(posedge clk_in);
        #1;
        if (locked !== 1'b1) begin
            $display("ERROR: PLL did not lock after three input clocks");
            $finish;
        end

        @(posedge clk_out);
        first_rise = $time;
        #1;
        if (led !== 1'b0) begin
            $display("ERROR: LED toggled before the second PLL clock edge");
            $finish;
        end

        @(posedge clk_out);
        second_rise = $time;
        #1;

        if ((second_rise - first_rise) != 20) begin
            $display("ERROR: clk_out period was %0d ns, expected 20 ns", second_rise - first_rise);
            $finish;
        end

        if (led !== 1'b1) begin
            $display("ERROR: LED did not toggle after two PLL clock edges");
            $finish;
        end

        $display("PASS: PLL clock and locked behavior are correct");
        $finish;
    end

endmodule
