`timescale 1ns/1ps

module tb_uart_image_input;

localparam W = 8;
localparam H = 6;

reg uart_rxd;
reg clk = 0;
reg rst_n;

wire [7:0] rx_data;
wire rx_valid;
wire [7:0] pixel_in;
wire pixel_valid;
wire SOF;
wire EOL;
wire frame_done;
wire [15:0] img_width, img_height;

localparam CLK_FREQ = 50_000_000;
localparam BAUD_RATE = 115200;
localparam BIT_CYCLES = CLK_FREQ / BAUD_RATE;
localparam BIT_TIME = BIT_CYCLES * 20;

integer rx_count = 0;
integer valid_count = 0;
integer sof_count = 0;
integer eol_count = 0;
integer done_count = 0;
integer error_count = 0;
integer i;


always #10 clk = ~clk;

uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) dut0(
    .clk(clk),
    .rst_n(rst_n),
    .uart_rxd(uart_rxd),
    .rx_data(rx_data),
    .rx_valid(rx_valid)
);

uart_frame_parser #(
    .MAX_W(W),
    .MAX_H(H)
    ) dut1(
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

task send_byte;
    input [7:0] data;
    integer bit_idx;

    begin
        uart_rxd = 1'b0;
        #BIT_TIME;
        for (bit_idx = 0; bit_idx < 8; bit_idx = bit_idx + 1) begin
            uart_rxd = data[bit_idx];
            #BIT_TIME;
        end
        uart_rxd = 1'b1;
        #BIT_TIME;
    end
endtask

initial begin
    uart_rxd = 1'b1;
    rst_n = 1'b0;

    repeat(3) @(negedge clk);
    rst_n = 1'b1;

    send_byte(8'hA5);
    send_byte(8'h5A);
    send_byte(W[15:8]);
    send_byte(W[7:0]);
    send_byte(H[15:8]);
    send_byte(H[7:0]);

    for (i = 0; i < W * H; i = i + 1) begin
        send_byte(i[7:0]);
    end

    repeat(10) @(negedge clk);

    $display("rx_count:    %d", rx_count);
    $display("valid_count: %d", valid_count);
    $display("sof_count:   %d", sof_count);
    $display("eol_count:   %d", eol_count);
    if (rx_count != 6 + W * H || valid_count != W * H ||
        sof_count != 1 || eol_count != H || done_count != 1) begin
        error_count = error_count + 1;
        $display("Frame count mismatch: done_count=%0d", done_count);
    end
    $display("error_count: %d", error_count);
    
    if (error_count == 0)
        $display("PASS: ALL TESTS PASSED");
    else
        $display("FAIL: TEST FAILED");

    $finish;
end

always @(negedge clk) begin
    if (rst_n && rx_valid) begin
        rx_count = rx_count + 1;
    end
    if (rst_n && pixel_valid) begin
        if (img_width !== W[15:0] || img_height !== H[15:0] ||
            frame_done !== (valid_count == W * H - 1)) begin
            error_count = error_count + 1;
            $display("Dimensions or frame_done error at pixel %d", valid_count);
        end
        if (frame_done)
            done_count = done_count + 1;
        if (pixel_in != valid_count) begin
            error_count = error_count + 1;
            $display("Pixel Error at %d", valid_count);
        end
        if (SOF !== (valid_count == 0)) begin
            error_count = error_count + 1;
            $display("SOF Error at pixel %d", valid_count);
        end
        if (EOL !== (valid_count % W == W - 1)) begin
            error_count = error_count + 1;
            $display("EOL Error at pixel %d", valid_count);
        end
        if (SOF)
            sof_count = sof_count + 1;

        if (EOL)
            eol_count = eol_count + 1;

        valid_count = valid_count + 1;
    end
    if (rst_n && !pixel_valid && (SOF || EOL || frame_done)) begin
        error_count = error_count + 1;
        $display("SOF/EOL without pixel_valid");
    end
end

endmodule