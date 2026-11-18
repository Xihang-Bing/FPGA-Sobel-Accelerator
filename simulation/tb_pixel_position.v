`timescale 1ns/1ps

module tb_pixel_position;
    reg clk = 1'b0;
    reg rst_n;
    reg pixel_valid;

    wire [2:0] x;
    wire [2:0] y;
	wire frame_error;
    wire sync_locked;
	
	reg SOF = 0;
	reg EOL = 0;

    reg [2:0] expected_x;
    reg [2:0] expected_y;
	reg expected_frame_error = 0;
    reg expected_sync_locked = 0;

    integer error_count = 0;
    integer count = 0;

    integer pixel_count = 0;

always #5 clk = ~clk;

pixel_position dut (
    .clk(clk),
    .rst_n(rst_n),
    .pixel_valid(pixel_valid),
    .x(x),
    .y(y),
	.SOF(SOF),
	.EOL(EOL),
	.frame_error(frame_error),
    .sync_locked(sync_locked)
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pixel_count <= 0;
		expected_frame_error <= 0;
    end
    else if (pixel_valid && !expected_sync_locked) begin
		  if (SOF) begin
			pixel_count <= 1;
            expected_frame_error <= EOL;
		  end
        else if (!expected_frame_error) begin
				if (EOL != ((pixel_count % 8) == 7)) begin
                expected_frame_error <= 1;
            end
				else if (pixel_count == 47) begin
					 pixel_count <= 0;
				end
				else begin
                pixel_count <= pixel_count + 1;
            end
        end
    end
end


always @(*) begin
    expected_x = pixel_count % 8;
    expected_y = (pixel_count / 8) % 6;
	 
end

initial begin
    rst_n = 1'b0;
    pixel_valid = 1'b0;
    expected_sync_locked = 1;
    SOF = 0;

    repeat (2) @(negedge clk);
    #20 rst_n = 1'b1;

    pixel_valid = 1'b1;
    repeat (2) @(negedge clk);

    SOF = 1;
    expected_sync_locked = 0;
    @(negedge clk);
    SOF = 0;
    
	 
	SOF = 1;
    pixel_valid = 1'b1;
	@(negedge clk);
	pixel_valid = 1'b0;
	EOL = 1;
	repeat (2) @(negedge clk);
	
	EOL = 1;	 
	SOF = 1;
	pixel_valid = 1;
	@(negedge clk);
	
	SOF = 0;
	EOL = 0;
	repeat (2) @(negedge clk);
	
    SOF = 1;
    EOL = 0;
    @(negedge clk);	 
	SOF = 0;

    repeat (6) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    repeat (7) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    repeat (7) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    repeat (7) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    repeat (7) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    repeat (7) @(negedge clk);
    EOL = 1;
    @(negedge clk);
    EOL = 0;

    SOF = 1;
    EOL = 0;
    @(negedge clk);	 
	SOF = 0;

	@(posedge clk);
	#1;
	$display("count: %d", count);
    $display("error_count: %d", error_count);
	 
	if (!error_count)
		$display("no error");
    $finish;
end

always @(posedge clk) begin
    #1;
    count <= count + 1'b1;
    if (rst_n) begin
	    if (x !== expected_x ||
					y !== expected_y ||
					frame_error !== expected_frame_error || 
                    sync_locked !== expected_sync_locked) begin
				error_count <= error_count + 1'b1;
				$display("ERROR!");
				$display("Actual: (%d,%d), locked=%d, frame_error=%b",x, y, sync_locked, frame_error);
				$display("Expected: (%d,%d), expected_sync_locked=%d, frame_error=%b", expected_x, expected_y, expected_sync_locked, expected_frame_error);
			end
    end
end

endmodule