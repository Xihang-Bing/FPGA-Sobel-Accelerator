module uart_tx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 2000000
)(
    input clk,
    input rst_n,

    input [7:0] tx_data,
    input tx_start,

    output reg uart_txd,
    output reg tx_busy
);

localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

localparam BIT_CYCLES = CLK_FREQ / BAUD_RATE;

reg [1:0] state;
reg [8:0] baud_count;
reg [2:0] bit_count;
reg [7:0] tx_shift;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE;
        uart_txd <= 1'b1;
        tx_busy <= 1'b0;
        baud_count <= 0;
        bit_count <= 0;
        tx_shift <= 0;
    end
    else begin
        case (state) 
            IDLE: begin
                uart_txd <= 1;
                tx_busy <= 0;
                if (tx_start) begin
                    tx_shift <= tx_data;
                    tx_busy <= 1'b1;
                    baud_count <= 0;
                    bit_count <= 0;
                    state <= START;
                end
            end

            START: begin
                uart_txd <= 1'b0;
                if (baud_count == BIT_CYCLES - 1) begin
                    baud_count <= 0;
                    state <= DATA;
                end
                else begin
                    baud_count <= baud_count + 1'b1;
                end
            end

            DATA: begin
                uart_txd <= tx_shift[bit_count];
                if (baud_count == BIT_CYCLES - 1) begin
                    baud_count <= 0;
                    if (bit_count == 7) begin
                        state <= STOP;
                    end
                    else begin
                        bit_count <= bit_count + 1;
                    end
                end
                else begin
                    baud_count <= baud_count + 1;
                end

            end

            STOP: begin
                uart_txd <= 1'b1;
                if (baud_count == BIT_CYCLES - 1) begin
                    baud_count <= 0;
                    tx_busy <= 0;
                    state <= IDLE;
                end
                else begin
                    baud_count <= baud_count + 1'b1;
                end
            end
        endcase
    end
end

endmodule


