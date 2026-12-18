module uart_frame_parser #(
    parameter MAX_W = 640,
    parameter MAX_H = 480,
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
    output reg frame_done,
    output reg [15:0] img_width,
    output reg [15:0] img_height
);

localparam WAIT_A5 = 3'd0;
localparam WAIT_5A = 3'd1;
localparam WIDTH_H = 3'd2;
localparam WIDTH_L = 3'd3;
localparam HEIGHT_H = 3'd4;
localparam HEIGHT_L = 3'd5;
localparam RECEIVE = 3'd6;

localparam TIMEOUT_CYCLES = (CLK_FREQ / 1000) * TIMEOUT_MS;
localparam TIMEOUT_BITS = $clog2(TIMEOUT_CYCLES);  
localparam X_BITS = $clog2(MAX_W);
localparam Y_BITS = $clog2(MAX_H);

wire [15:0] height_next;
wire [15:0] width_next;

reg [2:0] state;

reg [TIMEOUT_BITS-1:0] timeout_count;

reg [X_BITS - 1:0] x_cnt;
reg [Y_BITS - 1:0] y_cnt;

assign height_next = {img_height[15:8], rx_data};
assign width_next = {img_width[15:8], rx_data};

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= WAIT_A5;
        pixel_in <= 0;
        pixel_valid <= 0;
        SOF <= 0;
        EOL <= 0;
		timeout_count <= 0;
        frame_done <= 1'b0;
        x_cnt <= 0;
        y_cnt <= 0;
        img_height <= 0;
        img_width <= 0;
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
            state <= WAIT_A5;
            x_cnt <= 0;
            y_cnt <= 0;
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
                    state <= WIDTH_H;
                end
                if (rx_valid && rx_data != 8'hA5 && rx_data != 8'h5A) begin
                    state <= WAIT_A5;
                end
            end

            WIDTH_H: begin
                if (rx_valid) begin
                    img_width[15:8] <= rx_data;
                    state <= WIDTH_L;
                end
            end

            WIDTH_L: begin
                if (rx_valid) begin
                    if (width_next >= 3 && width_next <= MAX_W) begin
                        img_width <= width_next;
                        state <= HEIGHT_H;
                    end
                    else begin
                        state <= WAIT_A5;
                    end
                end
            end

            HEIGHT_H: begin
                if (rx_valid) begin
                    img_height[15:8] <= rx_data;
                    state <= HEIGHT_L;
                end
            end

            HEIGHT_L: begin
                if (rx_valid) begin
                    if (height_next >= 3 && height_next <= MAX_H) begin
                        img_height <= height_next;
                        x_cnt <= 0;
                        y_cnt <= 0;
                        state <= RECEIVE;
                    end
                    else begin
                        state <= WAIT_A5;
                    end
                end
            end
            
            RECEIVE:begin
                if (rx_valid) begin
                    pixel_in <= rx_data;
                    pixel_valid <= 1'b1;
                    if(x_cnt == 0 && y_cnt == 0) begin
                        SOF <= 1'b1;
                    end
                    if (x_cnt == img_width - 1) begin
                        EOL <= 1'b1;
                        x_cnt <= 0;
                        if(y_cnt == img_height - 1)begin
                            frame_done <= 1;
                            y_cnt <= 0;
                            state <= WAIT_A5;
                        end
                        else begin
                            y_cnt <= y_cnt + 1;
                        end
                    end
                    else begin
                        x_cnt <= x_cnt + 1;
                    end
                end
            end

            default: begin
                state <= WAIT_A5;
                x_cnt <= 0;
                y_cnt <= 0;
            end
            
        endcase
    end
end

endmodule




