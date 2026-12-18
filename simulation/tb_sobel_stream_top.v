`timescale 1ns/1ps

module tb_sobel_stream_top;

localparam MAX_W = 640;
localparam MAX_H = 480;
localparam X_BITS = 10;
localparam Y_BITS = 9;

localparam DRAIN_CYCLES = 20;

reg clk = 1'b0;
reg rst_n;

reg [7:0] pixel_in;
reg pixel_valid;
reg SOF;
reg EOL;

reg [15:0] img_width;
reg [15:0] img_height;

wire [7:0] sobel_out;
wire valid_out;
wire [X_BITS-1:0] x_out;
wire [Y_BITS-1:0] y_out;
wire frame_error;

reg [7:0] expected_sobel_out;
reg [X_BITS-1:0] expected_x;
reg [Y_BITS-1:0] expected_y;

integer pattern;
integer error_count = 0;
integer valid_count = 0;
integer input_count = 0;
integer count = 0;

integer test_count = 0;
integer pass_count = 0;

integer total_input = 0;
integer total_output = 0;
integer expected_count = 0;

reg checking = 0;

always #10 clk = ~clk;


//==================================================
// 测试图像生成函数
//==================================================

function [7:0] pixel_value;
    input integer px;
    input integer py;

    begin
        case (pattern)

            // 全黑
            0: pixel_value = 8'd0;

            // 全白
            1: pixel_value = 8'd255;

            // 全灰
            2: pixel_value = 8'd128;

            // 水平渐变
            3: pixel_value = px & 8'hFF;

            // 垂直渐变
            4: pixel_value = py & 8'hFF;

            // 斜向渐变
            5: pixel_value = (px + py) & 8'hFF;

            // 棋盘格
            6: pixel_value =
                ((px / 8 + py / 8) % 2)
                ? 8'd255 : 8'd0;

            // 非均匀灰度
            7: pixel_value =
                (px * 3 + py * 7 + px * py) & 8'hFF;

            default: pixel_value = 8'd0;

        endcase
    end
endfunction


//==================================================
// Sobel Golden Model
//==================================================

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


//==================================================
// DUT
//==================================================

sobel_stream_top #(
    .MAX_W(MAX_W),
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) dut (
    .clk(clk),
    .rst_n(rst_n),

    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),

    .img_width(img_width),
    .img_height(img_height),

    .sobel_out(sobel_out),
    .valid_out(valid_out),
    .x_out(x_out),
    .y_out(y_out),

    .frame_error(frame_error)
);


//==================================================
// 插入空闲周期
//==================================================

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


//==================================================
// 发送单个像素
//==================================================

task send_pixel;
    input [7:0] data;
    input [X_BITS-1:0] x;
    input [Y_BITS-1:0] y;

    begin
        @(negedge clk);

        pixel_in = data;
        pixel_valid = 1'b1;

        SOF = (x == 0 && y == 0);
        EOL = (x == img_width - 1);

        input_count = input_count + 1;
        total_input = total_input + 1;
    end
endtask


//==================================================
// 发送并验证完整图像
//==================================================

task send_frame;
    input integer width;
    input integer height;
    input integer mode;
    input integer idle_cycles;

    integer x;
    integer y;
    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        send_idle(2);

        img_width = width;
        img_height = height;
        pattern = mode;

        valid_count = 0;
        input_count = 0;

        expected_count = (width - 2) * (height - 2);

        checking = 1'b1;

        $display("================================");
        $display("TEST %0d", test_count);
        $display("Image size     : %0d x %0d",
            width, height);
        $display("Pattern        : %0d", mode);
        $display("Idle cycles    : %0d", idle_cycles);

        // 发送图像
        for (y = 0; y < height; y = y + 1) begin
            for (x = 0; x < width; x = x + 1) begin

                send_pixel(pixel_value(x, y), x, y);

                if (idle_cycles > 0)
                    send_idle(idle_cycles);

            end
        end

        // 停止输入，等待流水线排空
        send_idle(DRAIN_CYCLES);

        checking = 1'b0;

        // 检查输入数量
        if (input_count != width * height) begin

            error_count = error_count + 1;

            $display("ERROR: Input count mismatch");

            $display("Actual=%0d Expected=%0d",
                input_count, width * height);
        end

        // 检查输出数量
        if (valid_count != expected_count) begin

            error_count = error_count + 1;

            $display("ERROR: Output count mismatch");

            $display("Actual=%0d Expected=%0d",
                valid_count, expected_count);
        end

        $display("Input count    : %0d", input_count);
        $display("Output count   : %0d", valid_count);
        $display("Expected count : %0d", expected_count);
        $display("Frame errors   : %0d",
            error_count - error_before);

        if (error_count == error_before) begin
            pass_count = pass_count + 1;
            $display("PASS");
        end
        else begin
            $display("FAIL");
        end
    end
endtask


//==================================================
// 自动检查输出
//==================================================

always @(posedge clk) begin
    #1;

    if (rst_n) begin

        count = count + 1;

        // 检查帧错误
        if (frame_error !== 1'b0) begin

            error_count = error_count + 1;

            if (error_count <= 20)
                $display("ERROR: frame_error at %0t", $time);
        end

        // 检查有效输出
        if (valid_out === 1'b1) begin

            total_output = total_output + 1;

            if (!checking) begin

                error_count = error_count + 1;

                if (error_count <= 20)
                    $display("ERROR: Unexpected output");
            end

            else if (valid_count >= expected_count) begin

                error_count = error_count + 1;

                if (error_count <= 20)
                    $display("ERROR: Extra output");

                valid_count = valid_count + 1;
            end

            else begin

                expected_x =
                    (valid_count % (img_width - 2)) + 1;

                expected_y =
                    (valid_count / (img_width - 2)) + 1;

                expected_sobel_out =
                    sobel_expected(expected_x, expected_y);

                if (sobel_out !== expected_sobel_out ||
                    x_out !== expected_x ||
                    y_out !== expected_y) begin

                    error_count = error_count + 1;

                    // 限制错误打印数量，防止仿真刷屏
                    if (error_count <= 20) begin

                        $display("--------------------------------");

                        $display("ERROR: Test %0d, index %0d",
                            test_count, valid_count);

                        $display("Sobel actual=%0d expected=%0d",
                            sobel_out, expected_sobel_out);

                        $display("Actual coordinate=(%0d,%0d)",
                            x_out, y_out);

                        $display("Expected coordinate=(%0d,%0d)",
                            expected_x, expected_y);

                        $display("Time=%0t", $time);
                    end
                end

                valid_count = valid_count + 1;

            end
        end

        // 检查未知态
        else if (valid_out !== 1'b0) begin

            error_count = error_count + 1;

            if (error_count <= 20)
                $display("ERROR: valid_out is unknown");
        end
    end
end


//==================================================
// 主测试流程
//==================================================

initial begin

    rst_n = 0;

    pixel_in = 0;
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;

    img_width = 8;
    img_height = 6;
    pattern = 0;

    repeat (5) @(negedge clk);

    rst_n = 1;

    $display("================================");
    $display("SOBEL DYNAMIC SIZE TEST START");
    $display("================================");

    // TEST 1：普通小尺寸图像
    send_frame(8, 6, 5, 0);

    // TEST 2：最小合法图像
    send_frame(3, 3, 7, 0);

    // TEST 3：非标准尺寸棋盘格
    send_frame(17, 13, 6, 0);

    // TEST 4：最大分辨率全白
    send_frame(640, 480, 1, 0);

    // TEST 5：切换到小分辨率全灰
    send_frame(320, 240, 2, 0);

    // TEST 6：重新切换最大分辨率全黑
    send_frame(640, 480, 0, 0);

    // TEST 7：水平渐变
    send_frame(64, 48, 3, 0);

    // TEST 8：垂直渐变
    send_frame(64, 48, 4, 0);

    // TEST 9：非均匀灰度图像
    send_frame(128, 96, 7, 0);

    // TEST 10：像素间插入空闲周期
    send_frame(16, 12, 5, 3);

    // TEST 11：最大尺寸非均匀灰度
    send_frame(640, 480, 7, 0);

    // TEST 12：最大尺寸切换最小尺寸
    send_frame(3, 3, 5, 0);

    send_idle(10);

    $display("================================");
    $display("SOBEL DYNAMIC SIZE TEST FINISHED");
    $display("================================");

    $display("Total tests    : %0d", test_count);
    $display("Passed tests   : %0d", pass_count);
    $display("Failed tests   : %0d",
        test_count - pass_count);

    $display("Total input    : %0d", total_input);
    $display("Total output   : %0d", total_output);
    $display("Total cycles   : %0d", count);
    $display("Error count    : %0d", error_count);

    $display("================================");

    if (error_count == 0 && pass_count == test_count)
        $display("PASS: ALL TESTS PASSED");
    else
        $display("FAIL: TESTS FAILED");

    $finish;

end

endmodule