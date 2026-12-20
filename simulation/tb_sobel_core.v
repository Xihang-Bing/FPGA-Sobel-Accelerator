`timescale 1ns/1ps

module tb_sobel_core;

localparam X_BITS = 10;
localparam Y_BITS = 9;

reg clk = 1'b0;
reg rst_n;

reg window_valid;
reg [X_BITS-1:0] x_in;
reg [Y_BITS-1:0] y_in;

reg [X_BITS-1:0] expected_x;
reg [Y_BITS-1:0] expected_y;
reg [7:0] expected_sobel;
reg expected_valid;
reg [X_BITS-1:0] expected_x_d1 = 0;
reg [Y_BITS-1:0] expected_y_d1 = 0;
reg [7:0] expected_sobel_d1 = 0;
reg expected_valid_d1 = 0;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        expected_x_d1 <= 0;
        expected_y_d1 <= 0;
        expected_sobel_d1 <= 0;
        expected_valid_d1 <= 0;
    end else begin
        expected_x_d1 <= expected_x;
        expected_y_d1 <= expected_y;
        expected_sobel_d1 <= expected_sobel;
        expected_valid_d1 <= expected_valid;
    end
end

reg [7:0] p00, p01, p02;
reg [7:0] p10, p11, p12;
reg [7:0] p20, p21, p22;

wire [7:0] sobel_out;
wire valid_out;
wire [X_BITS-1:0] x_out;
wire [Y_BITS-1:0] y_out;

integer error_count = 0;
integer count = 0;

always #5 clk = ~clk;

sobel_core #(
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) core(
    .clk(clk),
    .rst_n(rst_n),
    .window_valid(window_valid),
    .x_out(x_out),
    .y_out(y_out),
    .valid_out(valid_out),
    .sobel_out(sobel_out),
    .x_in(x_in),
    .y_in(y_in),
    .p00(p00), .p01(p01), .p02(p02),
    .p10(p10), .p11(p11), .p12(p12),
    .p20(p20), .p21(p21), .p22(p22)
);

initial begin
    rst_n = 0;
    window_valid = 0;
    expected_valid = 0;
    expected_x = 0;
    expected_y = 0;
    expected_sobel = 0;
    x_in = 0;
    y_in = 0;

    @(negedge clk);

    p00 = 0; p01 = 0; p02 = 0;
    p10 = 0; p11 = 0; p12 = 0;
    p20 = 0; p21 = 0; p22 = 0;

    repeat (2) @(negedge clk);
	 @(negedge clk);
    rst_n = 1;

    //1
    p00 = 8'd100;
    p01 = 8'd100;
    p02 = 8'd100;

    p10 = 8'd100;
    p11 = 8'd100;
    p12 = 8'd100;

    p20 = 8'd100;
    p21 = 8'd100;
    p22 = 8'd100;

    window_valid = 1;

    x_in = 320;
    y_in = 240;

    expected_x = 320;
    expected_y = 240;

    expected_sobel = 8'd0;
    expected_valid = 1'b1;
	 
	 @(posedge clk);
	 #2;
	 @(negedge clk);
	
    // 2 Gx>0
    p00 = 8'd00;
    p01 = 8'd00;
    p02 = 8'd50;

    p10 = 8'd0;
    p11 = 8'd0;
    p12 = 8'd50;

    p20 = 8'd0;
    p21 = 8'd0;
    p22 = 8'd50;

    x_in = 500;
    y_in = 300;

    expected_x = 500;
    expected_y = 300;

    expected_sobel = 8'd200;
    expected_valid = 1'b1;

    @(posedge clk);
    #2;

    @(negedge clk);
	
    //3 Gx<0
    p00 = 8'd50;
    p01 = 8'd0;
    p02 = 8'd0;

    p10 = 8'd50;
    p11 = 8'd0;
    p12 = 8'd0;

    p20 = 8'd50;
    p21 = 8'd0;
    p22 = 8'd0;

    x_in = 638;
    y_in = 478;

    expected_x = 638;
    expected_y = 478;

    expected_sobel = 8'd200;
    expected_valid = 1'b1;


    @(posedge clk);
    #2;

    @(negedge clk);
	
    //4 Gy>0
    p00 = 8'd0;
    p01 = 8'd0;
    p02 = 8'd0;

    p10 = 8'd0;
    p11 = 8'd0;
    p12 = 8'd0;

    p20 = 8'd50;
    p21 = 8'd50;
    p22 = 8'd50;

    x_in = 300;
    y_in = 400;

    expected_sobel = 8'd200;
    expected_valid = 1'b1;
    expected_x = 300;
    expected_y = 400;

    @(posedge clk);
    #2;

    @(negedge clk);
	
    //5 Gy<0
    p00 = 8'd50;
    p01 = 8'd50;
    p02 = 8'd50;

    p10 = 8'd0;
    p11 = 8'd0;
    p12 = 8'd0;

    p20 = 8'd0;
    p21 = 8'd0;
    p22 = 8'd0;

    x_in = 200;
    y_in = 300;

    expected_sobel = 8'd200;
    expected_valid = 1'b1;
    expected_x = 200;
    expected_y = 300;

    @(posedge clk);
    #2;

    @(negedge clk);
	
    //6 255
    p00 = 8'd0;
    p01 = 8'd0;
    p02 = 8'd255;

    p10 = 8'd0;
    p11 = 8'd0;
    p12 = 8'd255;

    p20 = 8'd0;
    p21 = 8'd0;
    p22 = 8'd255;

    x_in = 638;
    y_in = 100;

    expected_sobel = 8'd255;
    expected_valid = 1'b1;

    expected_x = 638;
    expected_y = 100;

    @(posedge clk);
    #2;

    @(negedge clk);

    // 7 window_valid = 0
    window_valid = 1'b0;
    
    p00 = 8'd123;
    p01 = 8'd45;
    p02 = 8'd67;
    
    p10 = 8'd89;
    p11 = 8'd12;
    p12 = 8'd34;
    
    p20 = 8'd56;
    p21 = 8'd78;
    p22 = 8'd90;
    
    x_in = 455;
    y_in = 100;
    
    expected_valid = 1'b0;
    
    expected_sobel = 8'd255;
    expected_x = 638;
    expected_y = 100;
    
    @(posedge clk);
    #2;

    // Drain the pipeline and check the final invalid cycle.
    @(posedge clk);
    #2;

    if (!error_count) begin
        $display("no error");
    end
    else begin
        $display("error count: %d", error_count);
    end

    $display("count: %d", count);

    $finish;
end

reg [X_BITS-1:0] check_x;
reg [Y_BITS-1:0] check_y;
reg [7:0] check_sobel;
reg check_valid;
always @(posedge clk) begin
    // Compare after NBA against the previous edge's captured expectations.
    if (rst_n) begin
        check_x = expected_x_d1;
        check_y = expected_y_d1;
        check_sobel = expected_sobel_d1;
        check_valid = expected_valid_d1;
        #1;
        count <= count + 1;
	    if (x_out !== check_x ||
					y_out !== check_y ||
					sobel_out !== check_sobel ||
                    valid_out !== check_valid) begin
				error_count <= error_count + 1;
				$display("ERROR!");
				$display("Actual: (%d,%d), sobel_out=%d, valid_out=%b",
                    x_out, y_out, sobel_out, valid_out);
				$display("Expected: (%d,%d), expected_sobel=%d, expected_valid=%b", 
                    check_x, check_y, check_sobel, check_valid);
			end
    end
end
endmodule