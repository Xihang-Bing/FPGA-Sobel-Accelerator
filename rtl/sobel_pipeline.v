module sobel_pipeline#(

    parameter MAX_W = 640,
    parameter X_BITS = 10,
    parameter Y_BITS = 9   

    )(
    input clk,
    input rst_n,
    input [7:0] pixel_in,
    input pixel_valid,
    input [X_BITS - 1:0] x_in,
    input [Y_BITS - 1:0] y_in,
    input frame_error,

    output [7:0] sobel_out,
    output valid_out,
    output [X_BITS - 1:0] x_out,
    output [Y_BITS - 1:0] y_out
);

wire [7:0] p00, p01, p02;
wire [7:0] p10, p11, p12;
wire [7:0] p20, p21, p22;
wire [X_BITS - 1:0] center_x;
wire [Y_BITS - 1:0] center_y;
wire window_valid;

sobel_core #(
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) core(
    .p00(p00), .p01(p01), .p02(p02),
    .p10(p10), .p11(p11), .p12(p12),
    .p20(p20), .p21(p21), .p22(p22),
    .window_valid(window_valid),
    .clk(clk),
    .rst_n(rst_n),

    .x_in(center_x),
    .y_in(center_y),

    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out)
);

line_buffer_3x3 #(
    .MAX_W(MAX_W),
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) buffer(
    .p00(p00), .p01(p01), .p02(p02),
    .p10(p10), .p11(p11), .p12(p12),
    .p20(p20), .p21(p21), .p22(p22),
    .clk(clk),
    .rst_n(rst_n),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .x_in(x_in),
    .y_in(y_in),
    .frame_error(frame_error),
    .center_x(center_x),
    .center_y(center_y),
    .window_valid(window_valid)
);

endmodule