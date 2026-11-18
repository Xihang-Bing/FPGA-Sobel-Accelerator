module sobel_stream_top(
    input clk,
    input rst_n,

    input [7:0] pixel_in,
    input pixel_valid,
    input SOF,
    input EOL,

    output [7:0] sobel_out,
    output valid_out,
    output [2:0] x_out,
    output [2:0] y_out,

    output frame_error
);

wire [7:0] stream_pixel;
wire [2:0] stream_x;
wire [2:0] stream_y;
wire stream_valid;
wire stream_frame_error;

pixel_stream stream(
    .clk(clk),
    .rst_n(rst_n),

    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),

    .pixel_out(stream_pixel),
    .x_out(stream_x),
    .y_out(stream_y),
    .valid_out(stream_valid),
    .frame_error(stream_frame_error)
);

sobel_pipeline pipeline(
    .clk(clk),
    .rst_n(rst_n),

    .pixel_in(stream_pixel),
    .pixel_valid(stream_valid),
    .x_in(stream_x),
    .y_in(stream_y),
    .frame_error(stream_frame_error),

    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out)
);

assign frame_error = stream_frame_error;

endmodule