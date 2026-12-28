module uart_rx #(
    parameter integer CLKS_PER_BIT = 4
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_busy,
    output reg        rx_done,
    output reg        frame_error
);

    localparam integer COUNT_WIDTH = (CLKS_PER_BIT < 2) ? 1 : $clog2(CLKS_PER_BIT);
    localparam [1:0] IDLE  = 2'd0;
    localparam [1:0] START = 2'd1;
    localparam [1:0] DATA  = 2'd2;
    localparam [1:0] STOP  = 2'd3;

    reg [1:0] state;
    reg [COUNT_WIDTH-1:0] baud_count;
    reg [2:0] bit_index;
    reg [7:0] shift_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            baud_count  <= 0;
            bit_index   <= 0;
            shift_reg   <= 0;
            rx_data     <= 0;
            rx_valid    <= 1'b0;
            rx_busy     <= 1'b0;
            rx_done     <= 1'b0;
            frame_error <= 1'b0;
        end else begin
            rx_valid    <= 1'b0;
            rx_done     <= 1'b0;
            frame_error <= 1'b0;

            case (state)
                IDLE: begin
                    rx_busy    <= 1'b0;
                    baud_count <= 0;
                    bit_index  <= 0;
                    if (rx == 1'b0) begin
                        rx_busy <= 1'b1;
                        state   <= START;
                    end
                end

                START: begin
                    if (baud_count == CLKS_PER_BIT / 2 - 1) begin
                        baud_count <= 0;
                        if (rx == 1'b0) begin
                            state <= DATA;
                        end else begin
                            rx_busy <= 1'b0;
                            state   <= IDLE;
                        end
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                DATA: begin
                    if (baud_count == CLKS_PER_BIT - 1) begin
                        baud_count <= 0;
                        shift_reg <= {rx, shift_reg[7:1]};
                        if (bit_index == 3'd7) begin
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                STOP: begin
                    if (baud_count == CLKS_PER_BIT - 1) begin
                        baud_count <= 0;
                        rx_busy    <= 1'b0;
                        state      <= IDLE;
                        rx_done    <= 1'b1;
                        rx_data    <= shift_reg;
                        rx_valid   <= rx;
                        if (rx == 1'b0) begin
                            frame_error <= 1'b1;
                        end
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                default: begin
                    state   <= IDLE;
                    rx_busy <= 1'b0;
                end
            endcase
        end
    end

endmodule
