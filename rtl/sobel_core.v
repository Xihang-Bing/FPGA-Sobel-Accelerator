module sobel_core#(
    parameter X_BITS = 10,
    parameter Y_BITS = 9
)(
    input clk,
    input rst_n,
    input window_valid,
    input [X_BITS - 1:0] x_in,
    input [Y_BITS - 1:0] y_in,

    input [7:0] p00, p01, p02,
    input [7:0] p10, p11, p12,
    input [7:0] p20, p21, p22,

    output reg [7:0] sobel_out,
    output reg valid_out,
    output reg [X_BITS - 1:0] x_out,
    output reg [Y_BITS - 1:0] y_out
);

reg [9:0] Gx_pos;
reg [9:0] Gx_neg;
reg [9:0] Gy_pos;
reg [9:0] Gy_neg;

reg [10:0] Gx_abs;
reg [10:0] Gy_abs;
 
reg signed [10:0] Gx,Gy;
reg signed [10:0] Gx_d1,Gy_d1;
reg [10:0] G;

reg [7:0] sobel_comb;

reg valid_d1;
reg [X_BITS-1:0] x_d1;
reg [Y_BITS-1:0] y_d1;

always @(*) begin
    Gx_pos = {2'b00, p02} + {1'b0, p12, 1'b0} + {2'b00, p22};
    Gx_neg = {2'b00, p00} + {1'b0, p10, 1'b0} + {2'b00, p20};
    Gx = $signed({1'b0, Gx_pos}) - $signed({1'b0, Gx_neg});

    Gy_pos = {2'b00, p20} + {1'b0, p21, 1'b0} + {2'b00, p22};
    Gy_neg = {2'b00, p00} + {1'b0, p01, 1'b0} + {2'b00, p02};
    Gy = $signed({1'b0, Gy_pos}) - $signed({1'b0, Gy_neg});
end

always @(*) begin
    if (Gx_d1[10] == 1'b1) begin
        Gx_abs = -Gx_d1;
    end
    else begin
        Gx_abs = Gx_d1;
    end

    if (Gy_d1[10] == 1'b1) begin
        Gy_abs = -Gy_d1;
    end
    else begin
        Gy_abs = Gy_d1;
    end

    G = Gx_abs + Gy_abs;
    if (G > 8'd255) begin
        sobel_comb = 8'd255;
    end
    else begin
        sobel_comb = G[7:0];
    end

end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sobel_out <= 0;
        valid_out <= 0;
        x_out <= 0;
        y_out <= 0;
        Gx_d1 <= 0;
        Gy_d1 <= 0;
        valid_d1 <= 0;
        x_d1 <= 0;
        y_d1 <= 0;
    end
    else begin

        Gx_d1 <= Gx;
        Gy_d1 <= Gy;
        valid_d1 <= window_valid; 
        valid_out <= valid_d1;
        x_d1 <= x_in;
        y_d1 <= y_in;

        if (valid_d1) begin
            sobel_out <= sobel_comb;
            x_out <= x_d1;
            y_out <= y_d1;
        end

    end 
end
endmodule