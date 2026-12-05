`timescale 1ns/1ps

module tb_pixel_stream;
   localparam W = 640;
   localparam H = 480;
   localparam X_BITS = 10;
   localparam Y_BITS = 9;

   reg clk = 1'b0;
   reg rst_n;
   reg pixel_valid;
	reg [7:0] pixel_in;

   reg [X_BITS-1:0] expected_x;
   reg [Y_BITS-1:0] expected_y;

	reg expected_frame_error;

   wire [X_BITS-1:0] x_out;
   wire [Y_BITS-1:0] y_out;
	wire valid_out;
	wire [7:0] pixel_out;

   reg SOF;
   reg EOL;
   wire frame_error;
   
   integer pixel_count = 0;
   integer last_pixel_index = 0;
	integer error_count = 0;
   integer count = 0;
	
	reg [7:0] expected_pixel;
	reg expected_valid;

   integer row;
	  
always #5 clk = ~clk;
	  	  
pixel_stream #(
    .W(W),
    .H(H),
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
) stream (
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
    expected_x = last_pixel_index % W;
    expected_y = (last_pixel_index / W) % H;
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
		repeat (W - 4) @(negedge clk);
	  
	   pixel_in = 120;
      EOL <= 1;
      @(negedge clk);
      EOL <= 0;
 
  	   for (row = 1; row < H; row = row + 1) begin
        pixel_in = 150 + row * 10;

        repeat (W - 1) @(negedge clk);

        EOL = 1;
        @(negedge clk);
        EOL = 0;
      end
 
      SOF <= 1;
		pixel_in = 220;
      @(negedge clk);
      SOF <= 0;
	  
	  #1;
     if (!error_count) begin
        $display("no error");

     end
     $display("W = %d, H = %d", W, H);
     $display("count = %d", count);
     $display("error_count = %d", error_count);
	  
	  $display("SOF output: pixel=%d, position=(%d,%d), valid=%b",
         pixel_out, x_out, y_out, valid_out);
			
     $finish;
	  
     end

always @(posedge clk or negedge rst_n) begin
		if (!rst_n) begin
		   pixel_count <= 0;
		   last_pixel_index <= 0;
		   expected_frame_error <= 0;
			expected_pixel <= 0;
			expected_valid <= 0;
	   end  
      else begin
         expected_valid <= 0;
         if (pixel_valid) begin
			   if (SOF) begin
               if (EOL) begin
                  expected_frame_error <= 1;
               end
               else begin
				      last_pixel_index <= 0;
                  pixel_count <= 1;
				      expected_frame_error <= 0;
                  expected_pixel <= pixel_in;
                  expected_valid <= 1;
               end
				end
			else if (!expected_frame_error && pixel_count != 0) begin
				if (EOL != ((pixel_count % W) == W - 1)) begin
               expected_frame_error <= 1;
			   end
				else begin
               last_pixel_index <= pixel_count;
               expected_pixel <= pixel_in;
               expected_valid <= 1;
               if (pixel_count == W * H - 1) begin
                  pixel_count <= 0;
               end
               else begin
					   pixel_count <= pixel_count + 1'b1;
               end
		      end
		   end
      end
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
         $display("ERROR at count=%d", count);
            $display("Actual: pixel=%d, x=%d, y=%d, valid=%b, frame_error=%b",
                     pixel_out, x_out, y_out, valid_out, frame_error);
            $display("Expected: pixel=%d, x=%d, y=%d, valid=%b, frame_error=%b",
                     expected_pixel, expected_x, expected_y,
                     expected_valid, expected_frame_error);
			end
    end
end

endmodule