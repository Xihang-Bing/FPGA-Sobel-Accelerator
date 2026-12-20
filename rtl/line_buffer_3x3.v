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
reg [7:0] read_data_1;
reg [7:0] line_buffer_2 [0:MAX_W - 1];
reg [7:0] read_data_2;

reg [7:0] pixel_d1;
reg [X_BITS-1:0] x_d1;
reg [Y_BITS-1:0] y_d1;
reg valid_d1;

always @(posedge clk) begin
    if (pixel_valid && !frame_error) begin

        read_data_1 <= line_buffer_1[x_in];
        read_data_2 <= line_buffer_2[x_in];

        if (y_in[0] == 1'b0) begin
            line_buffer_1[x_in] <= pixel_in;
        end

        if (y_in[0] == 1'b1) begin
            line_buffer_2[x_in] <= pixel_in;
        end

    end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n)  begin
        pixel_d1 <= 0;
        x_d1 <= 0;
        y_d1 <= 0;
        valid_d1 <= 0;
    end
    else begin
        pixel_d1 <= pixel_in;
        x_d1 <= x_in;
        y_d1 <= y_in;
        valid_d1 <= (pixel_valid && !frame_error);
    end
end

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
        if (valid_d1) begin

            p02 <= y_d1[0] ? read_data_2 : read_data_1;
            p12 <= y_d1[0] ? read_data_1 : read_data_2;
            p22 <= pixel_d1;

            if (!x_d1) begin
                p00 <= 0;
                p01 <= 0;

                p10 <= 0;
                p11 <= 0;


                p20 <= 0;
                p21 <= 0;

            end

            else begin
                p00 <= p01;
                p01 <= p02;
                
                p10 <= p11;
                p11 <= p12;
                
                p20 <= p21;
                p21 <= p22;
                
                
            end
            if (x_d1 >= 2 && y_d1 >= 2) begin
                window_valid <= 1;
                center_x <= x_d1 - 1;
                center_y <= y_d1 - 1;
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