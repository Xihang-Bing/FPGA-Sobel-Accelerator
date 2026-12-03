module uart_frame_parser #(
    parameter W = 640,
    parameter H = 480,
	parameter CLK_FREQ = 50_000_000,
    parameter TIMEOUT_MS = 10_000
)(
    input clk,
    input rst_n,

    input [7:0] rx_data,
    input rx_valid,

    output reg [7:0] pixel_in,
    output reg pixel_valid,
    output reg SOF,
    output reg EOL,
    output reg frame_done
);

localparam WAIT_A5 = 2'd0;
localparam WAIT_5A = 2'd1;
localparam RECEIVE = 2'd2;
localparam TOTAL_PIXELS = W * H;
localparam COUNT_BITS = $clog2(TOTAL_PIXELS);
localparam TIMEOUT_CYCLES = (CLK_FREQ / 1000) * TIMEOUT_MS;
localparam TIMEOUT_BITS = $clog2(TIMEOUT_CYCLES);  

reg [1:0] state;
reg [COUNT_BITS-1:0] pixel_count;
reg [TIMEOUT_BITS-1:0] timeout_count;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= WAIT_A5;
        pixel_count <= 0;
        pixel_in <= 0;
        pixel_valid <= 0;
        SOF <= 0;
        EOL <= 0;
		timeout_count <= 0;
        frame_done <= 1'b0;
    end
    else begin 
        pixel_valid <= 1'b0;
        SOF <= 1'b0;
        EOL <= 1'b0;
        frame_done <= 1'b0;
        if (state == WAIT_A5 || rx_valid) begin
            timeout_count <= 0;
        end
        else if (timeout_count == TIMEOUT_CYCLES - 1) begin
            timeout_count <= 0;
            pixel_count <= 0;
            state <= WAIT_A5;
        end
        else begin
            timeout_count <= timeout_count + 1'b1;
        end
        case (state)
            WAIT_A5: begin
                if (rx_valid && rx_data == 8'hA5) begin
                    state <= WAIT_5A;
                end
            end

            WAIT_5A: begin
                if (rx_valid && rx_data == 8'h5A) begin
                    state <= RECEIVE;
                end
                if (rx_valid && rx_data != 8'hA5 && rx_data != 8'h5A) begin
                    state <= WAIT_A5;
                end
            end

            RECEIVE: begin
                if (rx_valid) begin
                    pixel_valid <= 1;
                    pixel_in <= rx_data;
                    if (pixel_count < TOTAL_PIXELS - 1) begin
                        pixel_count <= pixel_count + 1;
                    end
                    else begin
                        pixel_count <= 0;
                        state <= WAIT_A5;
                        frame_done <= 1'b1;
                    end
                    if (pixel_count % W == W - 1) begin
                            EOL <= 1;
                        end
                    if (pixel_count == 0) begin
                        SOF <= 1;
                    end 
                end
            end
        endcase
    end
end

endmodule




