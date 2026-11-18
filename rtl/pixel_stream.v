module pixel_stream(
    input clk,
    input rst_n,
    input [7:0] pixel_in,
    input pixel_valid,

    input SOF,
    input EOL,

    output reg [7:0] pixel_out,
    output reg [2:0] x_out,
    output reg [2:0] y_out,
    output reg valid_out,

    output frame_error
);

wire [2:0] x;
wire [2:0] y;

pixel_position u_position (
    .clk(clk),
    .rst_n(rst_n),
    .pixel_valid(pixel_valid),
    .x(x),
    .y(y),
    .SOF(SOF),
    .EOL(EOL),
    .frame_error(frame_error)
);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pixel_out <= 0;
        x_out <= 0;
        y_out <= 0;
        valid_out <= 0;
    end
    else if (pixel_valid &&
                (SOF ? !EOL :
                    !frame_error &&
                        (x != 3'd0 || y != 3'd0) &&
                             (EOL == (x == 3'd7) ) ) ) begin
         pixel_out <= pixel_in;
         valid_out <= 1;

         if (SOF) begin
            x_out <= 3'd0;
            y_out <= 3'd0;
         end
         else begin
            x_out <= x;
            y_out <= y;
         end         
    end
    else begin 
        valid_out <= 0;
    end
end
endmodule