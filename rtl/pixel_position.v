module pixel_position(
    input clk,
    input rst_n,

    input pixel_valid,
    
    output reg [2:0] x = 3'd0,
    output reg [2:0] y = 3'd0,
	 
	input SOF,
	input EOL,
	output reg frame_error,
    output reg sync_locked = 0


);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        x <= 0;
        y <= 0;
		frame_error <= 0;
        sync_locked <= 1;
    end
    else if (pixel_valid && sync_locked) begin
        if (SOF && EOL) begin
            frame_error <= 1;
        end
        else if (SOF) begin
            sync_locked <= 0;
            x <= 1;
			y <= 0;
			frame_error <= EOL;
        end           
    end 
    else if(!sync_locked && pixel_valid) begin
	     if (SOF) begin
			frame_error <= EOL;
            if (!EOL) begin
                x <= 1;
                y <= 0;
            end		
		  end
        else if (!frame_error) begin
		     if (EOL != (x ==7)) begin
                frame_error <= 1;
             end
             else if (x < 7) begin
                x <= x + 1'b1;
             end
             else if(y < 5) begin
                    y <= y + 1'b1;
                    x <= 0;
                   end
             else begin
                    x <= 0;
                    y <= 0;
                    sync_locked <= 1;
             end
    end			  
    end
end

endmodule