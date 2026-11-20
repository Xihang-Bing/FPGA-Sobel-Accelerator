`timescale 1ns/1ps

module tb_sobel_stream_top;

localparam W = 640;
localparam H = 480;
localparam X_BITS = 10;
localparam Y_BITS = 9;

reg clk = 1'b0;
reg rst_n;

reg [7:0] pixel_in;
reg pixel_valid;
reg SOF;
reg EOL;

wire [7:0] sobel_out;
wire valid_out;
wire [X_BITS-1:0] x_out;
wire [Y_BITS-1:0] y_out;
wire frame_error;

reg [7:0] expected_sobel_out = 8'd72;
reg [X_BITS-1:0] expected_x;
reg [Y_BITS-1:0] expected_y;

integer x, y;

integer error_count = 0;
integer valid_count = 0;
integer input_count = 0;
integer count = 0;

integer i;

function [7:0] pixel_value;
    input integer px;
    input integer py;
    begin
        pixel_value = (px + py) & 8'hFF;
    end
endfunction

function [7:0] sobel_expected;
    input integer cx;
    input integer cy;

    integer gx;
    integer gy;
    integer g;

    begin
        gx =
            pixel_value(cx + 1, cy - 1)
            + 2 * pixel_value(cx + 1, cy)
            + pixel_value(cx + 1, cy + 1)
            - pixel_value(cx - 1, cy - 1)
            - 2 * pixel_value(cx - 1, cy)
            - pixel_value(cx - 1, cy + 1);

        gy =
            pixel_value(cx - 1, cy + 1)
            + 2 * pixel_value(cx, cy + 1)
            + pixel_value(cx + 1, cy + 1)
            - pixel_value(cx - 1, cy - 1)
            - 2 * pixel_value(cx, cy - 1)
            - pixel_value(cx + 1, cy - 1);

        if (gx < 0)
            gx = -gx;

        if (gy < 0)
            gy = -gy;

        g = gx + gy;

        if (g > 255)
            sobel_expected = 8'd255;
        else
            sobel_expected = g;
    end
endfunction

always #5 clk = ~clk;

sobel_stream_top #(
    .W(W),
    .H(H),
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) dut(
    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out),
    .frame_error(frame_error),
    .clk(clk),
    .rst_n(rst_n),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL)
);

task send_idle;
    input integer cycles;
    integer i;
    begin
        for (i = 0; i < cycles; i = i + 1) begin
            @(negedge clk);
            pixel_valid = 1'b0;
            SOF = 1'b0;
            EOL = 1'b0;
        end
    end
endtask

task send_pixel;
    input [7:0] data;
    input [X_BITS-1:0] x;
    input [Y_BITS-1:0] y;
    begin
        @(negedge clk);

        pixel_in = data;
        pixel_valid = 1'b1;

        SOF = (x == 0 && y == 0);
        EOL = (x == W - 1);

        input_count = input_count + 1;
    end
endtask

task send_raw_pixel;
    input [7:0] data;
    input sof_in;
    input eol_in;
    begin
        @(negedge clk);

        pixel_in = data;
        pixel_valid = 1'b1;
        SOF = sof_in;
        EOL = eol_in;

        input_count = input_count + 1;
    end
endtask

initial begin
    rst_n = 0;
    pixel_in = 0;
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;
    #20;
    rst_n = 1;

    for (y = 0; y < H; y = y + 1) begin
        for (x = 0; x < W; x = x + 1) begin
            send_pixel(pixel_value(x, y), x, y);
        end
    end

    @(negedge clk);
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;

    repeat (5) @(posedge clk);
    @(negedge clk); 

    if (valid_count != (W - 2) * (H - 2)) begin
        $display("valid count error!");
        $display("valid count = %d",valid_count);
    end

    if (input_count != W * H) begin
        $display("input count error!");
        $display("input count = %d", input_count);
    end

    if (frame_error != 0) begin
        $display("frame error!");
    end

    $display("count = %d",count);
    $display("error count = %d",error_count);
    $display("valid count = %d",valid_count);
    $display("input count = %d",input_count);

    $finish;
end

always @(posedge clk) begin
    #1;
    if (rst_n) begin
        count = count + 1;
        if (valid_out) begin
            expected_x = (valid_count % (W - 2)) + 1;
            expected_y = (valid_count / (W - 2)) + 1;       
            expected_sobel_out = sobel_expected(expected_x, expected_y);
        if (sobel_out !== expected_sobel_out ||
                x_out !== expected_x ||
                y_out !== expected_y) begin
            error_count = error_count + 1;
            $display("error at index %d", valid_count);
            $display("sobel: actual=%d expected=%d",
                sobel_out, expected_sobel_out);
            $display("x: actual=%d expected=%d",
                x_out, expected_x);
            $display("y: actual=%d expected=%d",
                y_out, expected_y);
        end
            valid_count = valid_count + 1;
        end
    end
end

endmodule