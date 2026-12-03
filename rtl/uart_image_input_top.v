module uart_image_input_top #(
    parameter W = 640,
    parameter H = 480
)(
    input clk,
    input rst_n,
    input uart_rxd,
	 output reset_led
);

(* keep = "true" *) wire [7:0] rx_data;
(* keep = "true" *) wire rx_valid;
(* keep = "true" *) wire [7:0] pixel_in;
(* keep = "true" *) wire pixel_valid;
(* keep = "true" *) wire SOF;
(* keep = "true" *) wire EOL;
(* keep = "true" *) wire frame_done;
(* keep = "true" *) wire [7:0] sobel_out;
(* keep = "true" *) wire valid_out;
(* keep = "true" *) wire [9:0] x_out;
(* keep = "true" *) wire [8:0] y_out;

assign reset_led = ~rst_n;

uart_rx #(
    .CLK_FREQ(50_000_000),
    .BAUD_RATE(115200)
) u_uart_rx (
    .clk(clk),
    .rst_n(rst_n),
    .uart_rxd(uart_rxd),
    .rx_data(rx_data),
    .rx_valid(rx_valid)
);

uart_frame_parser #(
    .W(W),
    .H(H)
) u_parser (
    .clk(clk),
    .rst_n(rst_n),
    .rx_data(rx_data),
    .rx_valid(rx_valid),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),
    .frame_done(frame_done),
	 
);

sobel_stream_top #(
    .W(W),
    .H(H)
) u_sobel (
    .clk(clk),
    .rst_n(rst_n),

    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),

    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out)
);

endmodule