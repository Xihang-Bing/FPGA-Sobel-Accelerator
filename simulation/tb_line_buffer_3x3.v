`timescale 1ns/1ps

module tb_line_buffer_3x3;

localparam W = 640;
localparam H = 480;
localparam X_BITS = 10;
localparam Y_BITS = 9;

reg clk = 1'b0;
reg rst_n;
reg [7:0] pixel_in;
reg pixel_valid;
reg [X_BITS-1:0] x_in;
reg [Y_BITS-1:0] y_in;
reg frame_error;
reg [7:0] expected_p00, expected_p01, expected_p02;
reg [7:0] expected_p10, expected_p11, expected_p12;
reg [7:0] expected_p20, expected_p21, expected_p22;

wire [7:0] p00, p01, p02, p10, p11, p12, p20, p21, p22;
wire [X_BITS-1:0] center_x;
wire [Y_BITS-1:0] center_y;
wire window_valid;

integer error_count = 0;
integer count = 0;
integer valid_count = 0;
integer x, y;

reg [X_BITS-1:0] sampled_x = 0;
reg [Y_BITS-1:0] sampled_y = 0;
reg sampled_valid = 0;
reg [X_BITS-1:0] check_x;
reg [Y_BITS-1:0] check_y;
reg check_valid;

function [7:0] pixel_value;
    input integer px;
    input integer py;
    begin
        pixel_value = (px + py) & 8'hFF;
    end
endfunction

always #5 clk = ~clk;

line_buffer_3x3 #(
    .MAX_W(W),
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) uut(
    .clk(clk),
    .rst_n(rst_n),
    .window_valid(window_valid),
    .p00(p00),
    .p01(p01),
    .p02(p02),
    .p10(p10),
    .p11(p11),
    .p12(p12),
    .p20(p20),
    .p21(p21),
    .p22(p22),
    .x_in(x_in),
    .y_in(y_in),
	.frame_error(frame_error),
    .center_x(center_x),
    .center_y(center_y),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid)
);
task send_pixel;
    input [7:0] data;
    input [X_BITS-1:0] x;
    input [Y_BITS-1:0] y;
    begin
        @(negedge clk);
        pixel_in = data;
        x_in = x;
        y_in = y;
        pixel_valid = 1;
        @(negedge clk);
        pixel_valid = 0;
    end
endtask

initial begin
    rst_n = 0;
    pixel_in = 0;
    pixel_valid = 0;
    x_in = 0;
    y_in = 0;
    frame_error = 0;
    #20;
    rst_n = 1;

    for (y = 0; y < H; y = y + 1) begin
        for (x = 0; x < W; x = x + 1) begin
            send_pixel(pixel_value(x, y), x, y);
        end
    end
    repeat (3) @(negedge clk);
    if (valid_count != (W - 2) * (H - 2)) begin
        error_count = error_count + 1;
        $display("Window count mismatch");
    end
    $display("count = %d",count);
    $display("error count = %d",error_count);
    $display("valid count = %d",valid_count);

    #10;

    $finish;
end

always @(*) begin
    expected_p00 = pixel_value(center_x - 1, center_y - 1);
    expected_p01 = pixel_value(center_x,     center_y - 1);
    expected_p02 = pixel_value(center_x + 1, center_y - 1);

    expected_p10 = pixel_value(center_x - 1, center_y);
    expected_p11 = pixel_value(center_x,     center_y);
    expected_p12 = pixel_value(center_x + 1, center_y);

    expected_p20 = pixel_value(center_x - 1, center_y + 1);
    expected_p21 = pixel_value(center_x,     center_y + 1);
    expected_p22 = pixel_value(center_x + 1, center_y + 1);
end

always @(posedge clk) begin
    check_x = sampled_x - 1'b1;
    check_y = sampled_y - 1'b1;
    check_valid = sampled_valid && sampled_x >= 2 && sampled_y >= 2;
    sampled_x <= x_in;
    sampled_y <= y_in;
    sampled_valid <= rst_n && pixel_valid && !frame_error;
    #1;
    if (rst_n && window_valid !== check_valid) begin
        error_count = error_count + 1;
        $display("Window valid mismatch");
    end
    count <= count + 1;
    if (window_valid) begin
        if (center_x !== check_x ||
            center_y !== check_y) begin
            error_count = error_count + 1;
            $display("Coordinate Error");
        end
        else if (p00 !== expected_p00 ||
            p01 !== expected_p01 ||
            p02 !== expected_p02 ||
            p10 !== expected_p10 ||
            p11 !== expected_p11 ||
            p12 !== expected_p12 ||
            p20 !== expected_p20 ||
            p21 !== expected_p21 ||
            p22 !== expected_p22) begin
            error_count = error_count + 1;
            $display("pixel Error");
            $display("Pixel Error at center (%d,%d)", center_x, center_y);
            end
        else begin
            valid_count = valid_count + 1;
        end
    end
end

    endmodule

