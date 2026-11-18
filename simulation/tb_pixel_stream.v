`timescale 1ns/1ps

module tb_pixel_stream;
       reg clk = 1'b0;
       reg rst_n;
       reg pixel_valid;
	    reg [7:0] pixel_in;

       reg [2:0] expected_x;
       reg [2:0] expected_y;

		 reg expected_frame_error;

       wire [2:0] x_out;
       wire [2:0] y_out;
		 wire valid_out;
		 wire [7:0] pixel_out;

       wire [2:0] x;
       wire [2:0] y;

       reg SOF;
       reg EOL;
       wire frame_error;
       
       integer pixel_count = 0;
       integer last_pixel_index = 0;
		 integer error_count = 0;
       integer count = 0;
		 
		 reg [7:0] expected_pixel;
		 reg expected_valid;
	  
always #5 clk = ~clk;
	  	  
pixel_stream stream (
    .clk(clk),
    .rst_n(rst_n),
    .pixel_in(pixel_in),
    .pixel_valid(pixel_valid),
    .SOF(SOF),
    .EOL(EOL),
    .pixel_out(pixel_out),
    .x_out(x_out),
    .y_out(y_out),
    .valid_out(valid_out),
    .frame_error(frame_error)
);

always @(*) begin
        expected_x = last_pixel_index % 8;
        expected_y = (last_pixel_index / 8) % 6;
end

initial begin
      pixel_valid = 0;
      SOF = 0;
      EOL = 0;
      pixel_in = 0;
	   rst_n = 1'b0;

      #22 rst_n = 1'b1;

      @(negedge clk);

      SOF <= 1;
      pixel_valid = 1'b1;
      pixel_in = 100;
      @(negedge clk);
      SOF <= 0;

		pixel_in = 100;
		repeat (3) @(negedge clk);
      SOF <= 1;
      @(negedge clk);
      SOF <= 0;
       
	   pixel_in = 100;
		repeat (2) @(negedge clk);
		
		pixel_valid = 0;
		repeat (2) @(negedge clk);
		
		pixel_valid = 1;
		repeat (4) @(negedge clk);
	  
	   pixel_in = 120;
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
 
  	   pixel_in = 150;
      repeat (7) @(negedge clk);
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
	  
	   pixel_in = 100;
      repeat (7) @(negedge clk);
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
	  
	   pixel_in = 180;
      repeat (7) @(negedge clk);
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
 
      pixel_in = 200;
      repeat (7) @(negedge clk);
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
		
		pixel_in = 220;
      repeat (7) @(negedge clk);
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
 
      SOF <= 1;
		pixel_in = 220;
      @(negedge clk);
      SOF <= 0;
	  
	  #1;
     if (!error_count) begin
        $display("no error");

     end
	  
	  $display("SOF output: pixel=%d, position=(%d,%d), valid=%b",
         pixel_out, x_out, y_out, valid_out);
			
     $finish;
	  
     end

always @(posedge clk or negedge rst_n) begin
		expected_valid <= pixel_valid;
		if (!rst_n) begin
		   pixel_count <= 0;
		   last_pixel_index <= 0;
		   expected_frame_error <= 0;
			expected_pixel <= 0;
			expected_valid <= 0;
	   end  
      else if (pixel_valid) begin
			expected_pixel <= pixel_in;
			if (SOF) begin
				last_pixel_index <= 0;
            pixel_count <= 1;
				expected_frame_error <= EOL;
				end
			else if (!expected_frame_error) begin
				last_pixel_index <= pixel_count;
				if (EOL != ((pixel_count % 8) == 7)) begin
            expected_frame_error <= 1;
			 end
				else if (pixel_count < 47) begin
					pixel_count <= pixel_count + 1'b1;
          end
          else begin
					pixel_count <= 0;
          end
			end
          $display("%d，local：(%d,%d)", pixel_out, x_out, y_out);
		 end
     else begin
          $display("INVALID!");
    end
end

always @(negedge clk) begin
    count <= count + 1'b1;
    if (rst_n) begin
	    if (x_out !== expected_x || 
				y_out !== expected_y || 
				pixel_out !== expected_pixel ||
				valid_out !== expected_valid ||
				frame_error !== expected_frame_error) begin
            error_count <= error_count + 1'b1;
			$display("ERROR: x=%d, y=%d", x_out, y_out);
			end
    end
    $display("count: %d", count);
    $display("error_count: %d", error_count);
    if (!error_count) begin
        $display("no error");
    end
end

endmodule