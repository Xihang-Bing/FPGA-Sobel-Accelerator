`timescale 1ns/1ps

module tb_pixel_stream;

localparam X_BITS = 10;
localparam Y_BITS = 9;

reg clk = 0;
reg rst_n;

reg [7:0] pixel_in;
reg pixel_valid;
reg SOF;
reg EOL;

reg [15:0] img_width;
reg [15:0] img_height;

wire [7:0] pixel_out;
wire [X_BITS-1:0] x_out;
wire [Y_BITS-1:0] y_out;
wire valid_out;
wire frame_error;

reg [X_BITS-1:0] expected_x;
reg [Y_BITS-1:0] expected_y;
reg [7:0] expected_pixel;

integer valid_count = 0;
integer error_count = 0;
integer test_count = 0;

integer checking = 0;
integer i;

always #10 clk = ~clk;

pixel_stream #(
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
    .pixel_out(pixel_out),
    .x_out(x_out),
    .y_out(y_out),
    .valid_out(valid_out),
    .frame_error(frame_error)
);


//--------------------------------------------------
// 发送一个像素
//--------------------------------------------------

task send_pixel;
    input [7:0] data;
    input sof_in;
    input eol_in;

    begin
        @(negedge clk);

        pixel_in = data;
        pixel_valid = 1'b1;
        SOF = sof_in;
        EOL = eol_in;
    end
endtask


//--------------------------------------------------
// 插入空闲周期
//--------------------------------------------------

task send_idle;
    input integer cycles;
    integer j;

    begin
        for (j = 0; j < cycles; j = j + 1) begin
            @(negedge clk);

            pixel_valid = 1'b0;
            SOF = 1'b0;
            EOL = 1'b0;
        end
    end
endtask


//--------------------------------------------------
// 发送完整图像
//--------------------------------------------------

task send_frame;
    input integer width;
    input integer height;
    input integer idle_cycles;

    integer x;
    integer y;
    integer index;
    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: %0d x %0d",
            test_count, width, height);

        send_idle(1);

        img_width = width;
        img_height = height;

        valid_count = 0;
        checking = 1;

        for (y = 0; y < height; y = y + 1) begin
            for (x = 0; x < width; x = x + 1) begin

                index = y * width + x;

                send_pixel(
                    index[7:0],
                    (x == 0 && y == 0),
                    (x == width - 1)
                );

                if (idle_cycles > 0)
                    send_idle(idle_cycles);

            end
        end

        send_idle(3);

        checking = 0;

        if (valid_count != width * height) begin
            error_count = error_count + 1;

            $display("ERROR: valid_count = %0d, expected = %0d",
                valid_count, width * height);
        end

        if (frame_error !== 1'b0) begin
            error_count = error_count + 1;
            $display("ERROR: Unexpected frame_error");
        end

        $display("valid_count = %0d", valid_count);

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 提前产生EOL
//--------------------------------------------------

task test_early_eol;
    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: Early EOL", test_count);

        checking = 0;

        img_width = 8;
        img_height = 6;

        send_pixel(8'd0, 1, 0);
        send_pixel(8'd1, 0, 0);
        send_pixel(8'd2, 0, 0);

        // 第4个像素提前产生EOL
        send_pixel(8'd3, 0, 1);

        @(posedge clk);
        #2;

        if (frame_error !== 1'b1 ||
            valid_out !== 1'b0) begin

            error_count = error_count + 1;
            $display("ERROR: Early EOL detection failed");
        end

        // 错误后普通像素应被丢弃
        send_pixel(8'd4, 0, 0);

        @(posedge clk);
        #2;

        if (valid_out !== 1'b0 ||
            frame_error !== 1'b1) begin

            error_count = error_count + 1;
            $display("ERROR: Invalid pixel accepted");
        end

        send_idle(3);

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 行末缺少EOL
//--------------------------------------------------

task test_missing_eol;
    integer j;
    integer error_before;

    begin
        test_count = test_count + 1;
        error_before = error_count;

        $display("--------------------------------");
        $display("TEST %0d: Missing EOL", test_count);

        checking = 0;

        img_width = 8;
        img_height = 6;

        for (j = 0; j < 8; j = j + 1) begin
            send_pixel(
                j[7:0],
                (j == 0),
                1'b0
            );
        end

        @(posedge clk);
        #2;

        if (frame_error !== 1'b1 ||
            valid_out !== 1'b0) begin

            error_count = error_count + 1;
            $display("ERROR: Missing EOL detection failed");
        end

        send_idle(3);

        if (error_count == error_before)
            $display("PASS");
        else
            $display("FAIL");
    end
endtask


//--------------------------------------------------
// 自动检查像素和坐标
//--------------------------------------------------

always @(posedge clk) begin
    #1;

    if (rst_n && checking) begin

        if (valid_out !== pixel_valid) begin
            error_count = error_count + 1;
            $display("ERROR: valid_out mismatch at %0t", $time);
        end

        if (pixel_valid && frame_error !== 1'b0) begin
            error_count = error_count + 1;
            $display("ERROR: Unexpected frame_error at %0t",
                $time);
        end

        if (valid_out === 1'b1) begin

            expected_x = valid_count % img_width;
            expected_y = valid_count / img_width;
            expected_pixel = valid_count[7:0];

            if (pixel_out !== expected_pixel ||
                x_out !== expected_x ||
                y_out !== expected_y) begin

                error_count = error_count + 1;

                if (error_count <= 20) begin
                    $display("ERROR at index %0d", valid_count);

                    $display("Pixel: actual=%0d expected=%0d",
                        pixel_out, expected_pixel);

                    $display("Actual:   (%0d,%0d)",
                        x_out, y_out);

                    $display("Expected: (%0d,%0d)",
                        expected_x, expected_y);
                end
            end

            valid_count = valid_count + 1;
        end
    end
end


//--------------------------------------------------
// 主测试流程
//--------------------------------------------------

initial begin
    rst_n = 0;

    pixel_in = 0;
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;

    img_width = 8;
    img_height = 6;

    repeat (5) @(negedge clk);

    rst_n = 1;

    $display("================================");
    $display("PIXEL STREAM TEST START");
    $display("================================");

    // TEST 1：正常小图
    send_frame(8, 6, 0);

    // TEST 2：最小合法尺寸
    send_frame(3, 3, 0);

    // TEST 3：非标准尺寸
    send_frame(17, 13, 0);

    // TEST 4：最大分辨率
    send_frame(640, 480, 0);

    // TEST 5：动态切换分辨率
    send_frame(320, 240, 0);

    // TEST 6：再次切换小尺寸
    send_frame(8, 6, 0);

    // TEST 7：每个像素之间插入3个空闲周期
    send_frame(8, 6, 3);

    // TEST 8：提前产生EOL
    test_early_eol;

    // TEST 9：错误恢复
    send_frame(8, 6, 0);

    // TEST 10：缺少EOL
    test_missing_eol;

    // TEST 11：错误恢复并切换分辨率
    send_frame(16, 12, 0);

    send_idle(5);

    $display("================================");
    $display("Total tests : %0d", test_count);
    $display("Error count : %0d", error_count);
    $display("================================");

    if (error_count == 0)
        $display("PASS: ALL TESTS PASSED");
    else
        $display("FAIL: TESTS FAILED");

    $finish;
end

endmodule