`timescale 1ns/1ps

module tb_line_buffer_3x3;

reg clk = 1'b0;
reg rst_n;
reg [7:0] pixel_in;
reg pixel_valid;
reg [2:0] x_in, y_in;
reg frame_error;
reg [7:0] expected_p00, expected_p01, expected_p02;
reg [7:0] expected_p10, expected_p11, expected_p12;
reg [7:0] expected_p20, expected_p21, expected_p22;

wire [7:0] p00, p01, p02, p10, p11, p12, p20, p21, p22;
wire [2:0] center_x, center_y;
wire window_valid;

integer error_count = 0;
integer count = 0;
integer valid_count = 0;
integer x, y;

integer pixel_count = 0;

always #5 clk = ~clk;

line_buffer_3x3 uut(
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
    input [2:0] x, y;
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

    for(y = 0; y < 6; y = y + 1) begin
        for (x = 0; x < 8; x = x + 1) begin
            send_pixel(8*y+x, x, y);
        end
    end
    $display("count = %d",count);
    $display("error count = %d",error_count);
    $display("valid count = %d",valid_count);

    #10;

    $finish;
end

always @(*) begin
    expected_p00 = 8 * (center_y-1) + (center_x-1);
    expected_p01 = 8 * (center_y-1) + (center_x);
    expected_p02 = 8 * (center_y-1) + (center_x+1);

    expected_p10 = 8 * (center_y) + (center_x-1);
    expected_p11 = 8 * (center_y) + (center_x);
    expected_p12 = 8 * (center_y) + (center_x+1);

    expected_p20 = 8 * (center_y+1) + (center_x-1);
    expected_p21 = 8 * (center_y+1) + (center_x);
    expected_p22 = 8 * (center_y+1) + (center_x+1);
end

always @(posedge clk) begin
    #1;
    count <= count + 1;
    if (window_valid) begin
        if (center_x !== x_in - 1 ||
            center_y !== y_in - 1) begin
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

