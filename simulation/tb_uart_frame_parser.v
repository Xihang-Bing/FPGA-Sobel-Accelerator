
`timescale 1ns/1ps

module tb_uart_frame_parser;

localparam W = 8;
localparam H = 6;
localparam TOTAL_PIXELS = W * H;

reg clk = 0;
reg rst_n;
reg [7:0] rx_data = 0;
reg rx_valid = 0;

wire [7:0] pixel_in;
wire pixel_valid;
wire SOF;
wire EOL;

integer valid_count = 0;
integer sof_count = 0;
integer eol_count = 0;
integer error_count = 0;

integer i;

uart_frame_parser #(
    .W(W),
    .H(H)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .rx_data(rx_data),
    .rx_valid(rx_valid),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL)
);

always #10 clk = ~clk;

function [7:0] expected_pixel;
    input integer index;

    begin
        if (index < TOTAL_PIXELS) begin
            case (index)
                5: expected_pixel = 8'hA5;
                6: expected_pixel = 8'h5A;
                default: expected_pixel = index;
            endcase
        end
        else begin
            expected_pixel = 8'h80 + (index - TOTAL_PIXELS);
        end
    end
endfunction

task send_byte;
    input [7:0] data;

    begin
        @(negedge clk);
        rx_data = data;
        rx_valid = 1'b1;

        @(negedge clk);
        rx_valid = 1'b0;

        repeat(3) @(negedge clk);
    end
endtask

initial begin
    rst_n = 0;

    repeat(2) @(negedge clk);
    rst_n = 1;

    send_byte(8'hA5);
    send_byte(8'h33);
    send_byte(8'hA5);
    send_byte(8'hA5);
    send_byte(8'h5A);

    for (i = 0; i < TOTAL_PIXELS; i = i + 1) begin
        send_byte(expected_pixel(i));
    end

    send_byte(8'hA5);
    send_byte(8'h5A);

    for (i = 0; i < TOTAL_PIXELS; i = i + 1) begin
        send_byte(expected_pixel(TOTAL_PIXELS + i));
    end

    repeat(5) @(negedge clk);

    if (valid_count != 2 * TOTAL_PIXELS) begin
        error_count = error_count + 1;
        $display("valid_count error: %d", valid_count);
    end

    if (sof_count != 2) begin
        error_count = error_count + 1;
        $display("sof_count error: %d", sof_count);
    end

    if (eol_count != 2 * H) begin
        error_count = error_count + 1;
        $display("eol_count error: %d", eol_count);
    end

    $display("--------------------------------");
    $display("valid_count: %d", valid_count);
    $display("sof_count:   %d", sof_count);
    $display("eol_count:   %d", eol_count);
    $display("error_count: %d", error_count);
    $display("--------------------------------");

    if (error_count == 0)
        $display("PASS: ALL TESTS PASSED");
    else
        $display("FAIL: TEST FAILED");

    $finish;
end


always @(negedge clk) begin
    if (rst_n && pixel_valid) begin

        if (valid_count < 2 * TOTAL_PIXELS) begin

            if (pixel_in !== expected_pixel(valid_count)) begin
                error_count = error_count + 1;

                $display("Pixel Error at index %d", valid_count);
                $display("Actual:   %h", pixel_in);
                $display("Expected: %h",
                    expected_pixel(valid_count));
            end

            if (SOF !==
                ((valid_count % TOTAL_PIXELS) == 0)) begin

                error_count = error_count + 1;
                $display("SOF Error at index %d", valid_count);
            end
            
            if (EOL !==
                (((valid_count % TOTAL_PIXELS) % W) == W - 1)) begin

                error_count = error_count + 1;
                $display("EOL Error at index %d", valid_count);
            end

        end
        else begin
            error_count = error_count + 1;
            $display("Unexpected extra pixel!");
        end

        if (SOF)
            sof_count = sof_count + 1;
        else if (EOL)
            eol_count = eol_count + 1;

        valid_count = valid_count + 1;
    end
end

endmodule
