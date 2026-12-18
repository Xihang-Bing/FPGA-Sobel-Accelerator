`timescale 1ns/1ps

module tb_uart_frame_parser;

localparam MAX_W = 640;
localparam MAX_H = 480;

// 缩短仿真超时时间
localparam CLK_FREQ = 50_000_000;
localparam TIMEOUT_MS = 1;
localparam TIMEOUT_CYCLES = (CLK_FREQ / 1000) * TIMEOUT_MS;

reg clk = 0;
reg rst_n;
reg [7:0] rx_data;
reg rx_valid;

wire [7:0] pixel_in;
wire pixel_valid;
wire SOF;
wire EOL;
wire frame_done;
wire [15:0] img_width;
wire [15:0] img_height;

integer valid_count = 0;
integer sof_count = 0;
integer eol_count = 0;
integer done_count = 0;
integer error_count = 0;

integer expected_width;
integer expected_height;
integer expected_count;
integer expected_frames = 0;

integer test_count = 0;

reg checking;
reg [7:0] expected_pixel;
reg expected_sof;
reg expected_eol;
reg expected_done;

always #10 clk = ~clk;

uart_frame_parser #(
    .MAX_W(MAX_W),
    .MAX_H(MAX_H),
    .CLK_FREQ(CLK_FREQ),
    .TIMEOUT_MS(TIMEOUT_MS)
) dut (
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


//--------------------------------------------------
// 发送一个字节
//--------------------------------------------------

task send_byte;
    input [7:0] data;

    begin
        @(negedge clk);
        rx_data = data;
        rx_valid = 1'b1;

        @(negedge clk);
        rx_valid = 1'b0;

        repeat (2) @(negedge clk);
    end
endtask


//--------------------------------------------------
// 发送帧头及图像尺寸
//--------------------------------------------------

task send_header;
    input [15:0] width;
    input [15:0] height;

    begin
        send_byte(8'hA5);
        send_byte(8'h5A);

        send_byte(width[15:8]);
        send_byte(width[7:0]);

        send_byte(height[15:8]);
        send_byte(height[7:0]);
    end
endtask


//--------------------------------------------------
// 初始化单帧检查参数
//--------------------------------------------------

task init_checker;
    input integer width;
    input integer height;

    begin
        expected_width = width;
        expected_height = height;

        expected_count = width * height;

        valid_count = 0;
        sof_count = 0;
        eol_count = 0;
        done_count = 0;

        checking = 1'b1;
    end
endtask


//--------------------------------------------------
// 检查单帧统计结果
//--------------------------------------------------

task check_frame;
    begin
        repeat (5) @(negedge clk);

        if (valid_count != expected_count) begin
            error_count = error_count + 1;
            $display("ERROR: pixel count = %0d, expected = %0d",
                valid_count, expected_count);
        end

        if (sof_count != 1) begin
            error_count = error_count + 1;
            $display("ERROR: SOF count = %0d", sof_count);
        end

        if (eol_count != expected_height) begin
            error_count = error_count + 1;
            $display("ERROR: EOL count = %0d, expected = %0d",
                eol_count, expected_height);
        end

        if (done_count != 1) begin
            error_count = error_count + 1;
            $display("ERROR: frame_done count = %0d", done_count);
        end

        $display("Image size  : %0d x %0d",
            expected_width, expected_height);

        $display("Valid count : %0d", valid_count);
        $display("SOF count   : %0d", sof_count);
        $display("EOL count   : %0d", eol_count);
        $display("Done count  : %0d", done_count);

        checking = 1'b0;
    end
endtask


//--------------------------------------------------
// 发送一张完整图像
//--------------------------------------------------

task send_frame;
    input integer width;
    input integer height;

    integer i;
    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: Frame %0d x %0d",
            test_count, width, height);

        init_checker(width, height);

        send_header(width, height);

        for (i = 0; i < width * height; i = i + 1) begin
            send_byte(i[7:0]);
        end

        check_frame;

        expected_frames = expected_frames + 1;

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 非法尺寸测试
//--------------------------------------------------

task test_invalid_size;
    input integer width;
    input integer height;

    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: Invalid size %0d x %0d",
            test_count, width, height);

        checking = 1'b0;

        send_header(width, height);

        send_byte(8'h11);
        send_byte(8'h22);
        send_byte(8'h33);

        repeat (5) @(negedge clk);

        if (dut.state !== dut.WAIT_A5) begin
            error_count = error_count + 1;
            $display("ERROR: Failed to return to WAIT_A5");
        end

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 超时恢复测试
//--------------------------------------------------

task test_timeout;
    integer error_before;
    integer i;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: Timeout recovery", test_count);

        init_checker(8, 6);

        send_header(8, 6);

        // 只发送10个像素，然后停止发送
        for (i = 0; i < 10; i = i + 1) begin
            send_byte(i[7:0]);
        end

        repeat (TIMEOUT_CYCLES + 10) @(negedge clk);

        if (valid_count != 10) begin
            error_count = error_count + 1;
            $display("ERROR: Unexpected pixel count");
        end

        if (done_count != 0) begin
            error_count = error_count + 1;
            $display("ERROR: Incomplete frame marked done");
        end

        if (dut.state !== dut.WAIT_A5) begin
            error_count = error_count + 1;
            $display("ERROR: Timeout state recovery failed");
        end

        if (dut.x_cnt !== 0 || dut.y_cnt !== 0) begin
            error_count = error_count + 1;
            $display("ERROR: Coordinate reset failed");
        end

        checking = 1'b0;

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 自动检查像素数据及控制信号
//--------------------------------------------------

always @(posedge clk) begin
    #1;

    if (rst_n) begin

        if (pixel_valid === 1'b1) begin

            if (!checking) begin
                error_count = error_count + 1;
                $display("ERROR: Unexpected pixel output");
            end
            else begin

                expected_pixel = valid_count[7:0];

                expected_sof = (valid_count == 0);

                expected_eol =
                    (valid_count % expected_width
                    == expected_width - 1);

                expected_done =
                    (valid_count == expected_count - 1);

                // 检查像素值
                if (pixel_in !== expected_pixel) begin
                    error_count = error_count + 1;

                    $display("ERROR: Pixel[%0d] actual=%h expected=%h",
                        valid_count, pixel_in, expected_pixel);
                end

                // 检查宽高
                if (img_width !== expected_width ||
                    img_height !== expected_height) begin

                    error_count = error_count + 1;

                    $display("ERROR: Size actual=%0dx%0d expected=%0dx%0d",
                        img_width, img_height,
                        expected_width, expected_height);
                end

                // 检查SOF位置
                if (SOF !== expected_sof) begin
                    error_count = error_count + 1;
                    $display("ERROR: SOF at pixel %0d",
                        valid_count);
                end

                // 检查EOL位置
                if (EOL !== expected_eol) begin
                    error_count = error_count + 1;
                    $display("ERROR: EOL at pixel %0d",
                        valid_count);
                end

                // 检查frame_done位置
                if (frame_done !== expected_done) begin
                    error_count = error_count + 1;
                    $display("ERROR: frame_done at pixel %0d",
                        valid_count);
                end

                if (SOF)
                    sof_count = sof_count + 1;

                if (EOL)
                    eol_count = eol_count + 1;

                if (frame_done)
                    done_count = done_count + 1;

                valid_count = valid_count + 1;

            end
        end
        else begin

            // 无有效像素时，控制信号必须为0
            if (pixel_valid !== 1'b0 ||
                SOF !== 1'b0 ||
                EOL !== 1'b0 ||
                frame_done !== 1'b0) begin

                error_count = error_count + 1;
                $display("ERROR: Invalid control signals");
            end
        end
    end
end


//--------------------------------------------------
// 主测试流程
//--------------------------------------------------

initial begin
    rst_n = 1'b0;
    rx_data = 0;
    rx_valid = 0;
    checking = 0;

    repeat (5) @(negedge clk);

    rst_n = 1'b1;

    $display("================================");
    $display("UART FRAME PARSER TEST START");
    $display("================================");

    // TEST 1：正常小尺寸图像
    send_frame(8, 6);

    // TEST 2：最小合法尺寸
    send_frame(3, 3);

    // TEST 3：非标准尺寸
    send_frame(17, 13);

    // TEST 4：最大合法尺寸
    send_frame(640, 480);

    // TEST 5、6：连续切换分辨率
    send_frame(320, 240);
    send_frame(8, 6);

    // TEST 7：宽度超出上限
    test_invalid_size(641, 480);

    // TEST 8：高度超出上限
    test_invalid_size(640, 481);

    // TEST 9：宽度过小
    test_invalid_size(2, 6);

    // TEST 10：高度过小
    test_invalid_size(8, 2);

    // TEST 11：宽高为0
    test_invalid_size(0, 0);

    // TEST 12：接收中途超时
    test_timeout;

    // TEST 13：超时后重新接收
    send_frame(8, 6);

    // 错误帧头及重复帧头
    send_byte(8'hA5);
    send_byte(8'h33);
    send_byte(8'hA5);

    // TEST 14：帧头重新同步
    send_frame(8, 6);

    repeat (10) @(negedge clk);

    $display("================================");
    $display("Total tests    : %0d", test_count);
    $display("Complete frames: %0d", expected_frames);
    $display("Error count    : %0d", error_count);
    $display("================================");

    if (error_count == 0)
        $display("PASS: ALL TESTS PASSED");
    else
        $display("FAIL: TESTS FAILED");

    $finish;
end

endmodule