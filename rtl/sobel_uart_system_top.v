module sobel_uart_system_top(
    input clk,
    input rst_n,
    input uart_rxd,
    
    
    output overflow,
    output uart_txd
    );

wire [7:0] sobel_out;
wire valid_out;

wire [7:0] tx_data;
wire [7:0] rx_data;
wire tx_start, tx_busy;
wire rx_valid;
wire [7:0] pixel_in;
wire pixel_valid;
wire SOF;
wire EOL;
wire frame_done;
wire [15:0] img_width;
wire [15:0] img_height;

sobel_uart_bridge dut1(
    .clk(clk),
    .rst_n(rst_n),
    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .tx_busy(tx_busy),
    .tx_data(tx_data),
    .tx_start(tx_start),
    .overflow(overflow)
);

uart_tx dut2(
    .clk(clk),
    .rst_n(rst_n),
    .tx_data(tx_data),
    .tx_start(tx_start),
    .tx_busy(tx_busy),
    .uart_txd(uart_txd)
);

uart_rx dut3 (
    .clk(clk),
    .rst_n(rst_n),
    .uart_rxd(uart_rxd),
    .rx_data(rx_data),
    .rx_valid(rx_valid)
);

uart_frame_parser #(
    .MAX_W(640),
    .MAX_H(480)
) dut4 (
    .clk(clk),
    .rst_n(rst_n),
    .rx_data(rx_data),
    .rx_valid(rx_valid),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),
    .frame_done(frame_done),
    .img_width(img_width),
    .img_height(img_height)
);

sobel_stream_top #(
    .MAX_W(640)
) dut5 (
    .clk(clk),
    .rst_n(rst_n),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),
    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(),
    .y_out(),
    .frame_error(),
    .img_width(img_width),
    .img_height(img_height)
    );

endmodule