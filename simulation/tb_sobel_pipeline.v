`timescale 1ns/1ps

module tb_sobel_pipeline;

reg clk = 1'b0;
reg rst_n;

reg [7:0] pixel_in;

reg pixel_valid;
reg frame_error;

reg [7:0] expected_sobel_out = 8'd72;

reg [2:0] x_in;
reg [2:0] y_in;

reg [2:0] expected_x;
reg [2:0] expected_y;

wire [7:0] sobel_out;
wire valid_out;
wire [2:0] x_out;
wire [2:0] y_out;

integer error_count = 0;
integer valid_count = 0;
integer count = 0;

integer x, y;

always #5 clk = ~clk;

sobel_pipeline dut(
    .clk(clk),
    .rst_n(rst_n),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .x_in(x_in),
    .y_in(y_in),
    .frame_error(frame_error),

    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out)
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

    @(negedge clk);

    pixel_valid = 0;

    #10;

    if (valid_count != 24) begin
        $display("valid count error!");
        $display("valid count = %d",valid_count);
    end

    $display("count = %d",count);
    $display("error count = %d",error_count);
    $display("valid count = %d",valid_count);

    $finish;
end

always @(posedge clk) begin
    #1;
    if (rst_n) begin
        count <= count + 1;
        if (valid_out) begin
            expected_x = (valid_count % 6) + 1;
            expected_y = (valid_count / 6) + 1;
	        if (sobel_out !== expected_sobel_out ||
                x_out !== expected_x ||
                y_out !== expected_y) begin
                error_count = error_count + 1;
                $display("error!");
                $display("sobel_out = %d",sobel_out);
                $display("expected_sobel_out = %d",expected_sobel_out);
                $display("actual:(%d, %d)",x_out, y_out);
                $display("expected:(%d, %d)",expected_x, expected_y);
            end
            valid_count = valid_count + 1;
        end
    end
end

endmodule