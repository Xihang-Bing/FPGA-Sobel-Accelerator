module line_buffer_3x3#(
    parameter MAX_W = 640,
    parameter X_BITS = 10,
    parameter Y_BITS = 9
)(
    input clk,
    input rst_n,
    input [7:0] pixel_in,
    input pixel_valid,
    input [X_BITS - 1:0] x_in,
    input [Y_BITS - 1:0] y_in,
    input frame_error,

    output reg [7:0] p00, p01, p02, p10, p11, p12, p20, p21, p22,
    output reg [X_BITS - 1:0] center_x,
    output reg [Y_BITS - 1:0] center_y,
    output reg window_valid

);


reg [7:0] line_buffer_1 [0:MAX_W - 1];
reg [7:0] line_buffer_2 [0:MAX_W - 1];

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)  begin
        p00 <= 0;
        p01 <= 0;
        p02 <= 0;

        p10 <= 0;
        p11 <= 0;
        p12 <= 0;

        p20 <= 0;
        p21 <= 0;
        p22 <= 0;

        center_x <= 0;
        center_y <= 0;
        window_valid <= 0;
    end
    else begin
        window_valid <= 0;
        if (pixel_valid && !frame_error) begin
            line_buffer_2[x_in] <= line_buffer_1[x_in];
            line_buffer_1[x_in] <= pixel_in;
            if (!x_in) begin
                p00 <= 0;
                p01 <= 0;
                p02 <= line_buffer_2[x_in];

                p10 <= 0;
                p11 <= 0;
                p12 <= line_buffer_1[x_in];

                p20 <= 0;
                p21 <= 0;
                p22 <= pixel_in;

                end
            else begin
                p00 <= p01;
                p01 <= p02;
                p02 <= line_buffer_2[x_in];
                p10 <= p11;
                p11 <= p12;
                p12 <= line_buffer_1[x_in];
                p20 <= p21;
                p21 <= p22;
                p22 <= pixel_in;
            end
            if (x_in >= 2 && y_in >= 2) begin
                window_valid <= 1;
                center_x <= x_in - 1;
                center_y <= y_in - 1;
            end
            else begin
                center_x <= 0;
                center_y <= 0;
                end
        end
        else begin
            center_x <= 0;
            center_y <= 0;   
            end
        end
end



endmodule