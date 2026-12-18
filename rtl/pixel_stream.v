module pixel_stream #(

    parameter X_BITS = 10,
    parameter Y_BITS = 9   

    )(

    input clk,
    input rst_n,
    input [7:0] pixel_in,
    input pixel_valid,

    input SOF,
    input EOL,
    input [15:0] img_width,
    input [15:0] img_height,

    output reg [7:0] pixel_out,
    output reg [X_BITS - 1:0] x_out,
    output reg [Y_BITS - 1:0] y_out,
    output reg valid_out,

    output frame_error
);

wire [X_BITS - 1:0] x;
wire [Y_BITS - 1:0] y;

pixel_position #(
    .X_BITS(X_BITS),
    .Y_BITS(Y_BITS)
    ) u_position (
    .img_width(img_width),
    .img_height(img_height),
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
                        (x != 0 || y != 0) &&
                             (EOL == (x == img_width - 1) ) ) ) begin
         pixel_out <= pixel_in;
         valid_out <= 1;

         if (SOF) begin
            x_out <= 0;
            y_out <= 0;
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