module uart_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 2000000
    
)(
    input clk,
    input rst_n,
    input uart_rxd,

    output reg [7:0] rx_data,
    output reg rx_valid
);

reg [1:0] state;
reg rx_sync1;
reg rx_sync2;

reg [8:0] baud_count;
reg [2:0] bit_count;
reg [7:0] rx_shift;

localparam BIT_CYCLES = CLK_FREQ / BAUD_RATE;
localparam HALF_BIT_CYCLES = BIT_CYCLES / 2;
localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rx_sync1 <= 1'b1;
        rx_sync2 <= 1'b1;
    end
    else begin
        rx_sync1 <= uart_rxd;
        rx_sync2 <= rx_sync1;
    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE;
        baud_count <= 0;
        rx_shift <= 0;
        rx_data <= 0;
        rx_valid <= 0;
        bit_count <= 0;
    end
    else begin
        rx_valid <= 0;
        case (state)
            IDLE: begin
                baud_count <= 0;
                bit_count <= 0;
                if(!rx_sync2) begin
                    state <= START;
                end
            end

            START: begin
                if (baud_count < HALF_BIT_CYCLES - 1) begin
                    baud_count <= baud_count + 1;
                end
                else begin
                    baud_count <= 0;
                    if (!rx_sync2) begin
                        state <= DATA;
                    end
                    else begin
                        state <= IDLE;
                    end
                end
            end

            DATA: begin
                if (baud_count < BIT_CYCLES - 1) begin
                    baud_count <= baud_count + 1;
                end
                else begin
                    baud_count <= 0;
                    rx_shift[bit_count] <= rx_sync2;
                    if (bit_count == 7) begin
                        state <= STOP;
                    end
                    else begin
                        bit_count <= bit_count + 1;
                    end
                end
            end

            STOP: begin
                if (baud_count < BIT_CYCLES - 1) begin
                    baud_count <= baud_count + 1;
                end
                else begin
                    baud_count <= 0;
                    if (rx_sync2) begin
                        rx_data <= rx_shift;
                        rx_valid <= 1'b1;
                    end
                    state <= IDLE;
                end
            end

            default: state <= IDLE;
            
        endcase
    end

end



endmodule