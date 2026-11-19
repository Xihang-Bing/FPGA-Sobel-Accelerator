`timescale 1ns/1ps

module tb_sobel_stream_top;

reg clk = 1'b0;
reg rst_n;

reg [7:0] pixel_in;
reg pixel_valid;
reg SOF;
reg EOL;

wire [7:0] sobel_out;
wire valid_out;
wire [2:0] x_out;
wire [2:0] y_out;
wire frame_error;

reg [7:0] expected_sobel_out = 8'd72;
reg [2:0] expected_x;
reg [2:0] expected_y;

reg [7:0] input_mem [0:383];
reg [7:0] expected_sobel_mem [0:191];
reg [2:0] expected_x_mem [0:191];
reg [2:0] expected_y_mem [0:191];

integer x, y;

integer error_count = 0;
integer valid_count = 0;
integer input_count = 0;
integer count = 0;

integer i;

always #5 clk = ~clk;

sobel_stream_top dut(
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
    input [2:0] x, y;
    begin
        @(negedge clk);

        pixel_in = data;
        pixel_valid = 1'b1;

        SOF = (x == 0 && y == 0);
        EOL = (x == 7);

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
    $readmemh("D:/sobel_proj/vectors/input.hex", input_mem);
    $readmemh("D:/sobel_proj/vectors/expected_sobel.hex", expected_sobel_mem);
    $readmemh("D:/sobel_proj/vectors/expected_x.hex", expected_x_mem);
    $readmemh("D:/sobel_proj/vectors/expected_y.hex", expected_y_mem);
end

initial begin
    rst_n = 0;
    pixel_in = 0;
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;
    #20;
    rst_n = 1;

    for (i = 0; i < 384; i = i + 1) begin
        send_raw_pixel(
            input_mem[i],
            (i % 48 == 0),
            (i % 8 == 7)
        );
    end

    @(negedge clk);
    pixel_valid = 0;
    SOF = 0;
    EOL = 0;

    repeat (5) @(posedge clk);
    @(negedge clk); 

    if (valid_count != 192) begin
        $display("valid count error!");
        $display("valid count = %d",valid_count);
    end

    if (input_count != 384) begin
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

initial begin
    #1;
    $display("input[0] = %h", input_mem[0]);
    $display("input[48] = %h", input_mem[48]);

    $display("expected[0] = %h", expected_sobel_mem[0]);
    $display("expected[24] = %h", expected_sobel_mem[24]);

    $display("x[0] = %d, y[0] = %d",
             expected_x_mem[0], expected_y_mem[0]);

    $display("x[24] = %d, y[24] = %d",
             expected_x_mem[24], expected_y_mem[24]);
end

always @(posedge clk) begin
    #1;
    if (rst_n) begin
        count = count + 1;

        if (valid_out) begin

            if (valid_count < 192) begin

                if (sobel_out !== expected_sobel_mem[valid_count] ||
                    x_out !== expected_x_mem[valid_count] ||
                    y_out !== expected_y_mem[valid_count]) begin

                    error_count = error_count + 1;

                    $display("error at index %d", valid_count);

                    $display("sobel: actual=%d expected=%d",
                        sobel_out, expected_sobel_mem[valid_count]);

                    $display("x: actual=%d expected=%d",
                        x_out, expected_x_mem[valid_count]);

                    $display("y: actual=%d expected=%d",
                        y_out, expected_y_mem[valid_count]);

                end

            end
            else begin
                error_count = error_count + 1;
                $display("unexpected extra output!");
            end

            valid_count = valid_count + 1;
        end
    end
end

endmodule