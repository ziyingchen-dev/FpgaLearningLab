// Beginner simulation model only; replace with vendor PLL IP for FPGA hardware.
module pll_sim_model (
    input  wire clk_in,
    input  wire rst_n,
    output reg  clk_out,
    output reg  locked
);

    reg [1:0] lock_count;

    // Wait for three input-clock edges, then report that the PLL is ready.
    // Once locked, toggle clk_out on each input rising edge (divide by 2).
    always @(posedge clk_in or negedge rst_n) begin
        if (!rst_n) begin
            lock_count <= 0;
            clk_out    <= 0;
            locked     <= 0;
        end else if (!locked) begin
            if (lock_count == 2'd2) begin
                locked <= 1;
            end else begin
                lock_count <= lock_count + 1'b1;
            end
        end else begin
            clk_out <= ~clk_out;
        end
    end

endmodule
