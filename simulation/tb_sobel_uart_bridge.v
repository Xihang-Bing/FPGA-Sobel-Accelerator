`timescale 1ns/1ps

module tb_sobel_uart_bridge();

reg clk = 0;
reg rst_n;
reg [7:0] sobel_out;
reg valid_out;
reg tx_busy;

wire [7:0] tx_data;
wire tx_start;
wire overflow;

integer error_count = 0;

always #10 clk = ~clk;

sobel_uart_bridge dut(
    .clk(clk),
    .rst_n(rst_n),

    .sobel_out(sobel_out),
    .valid_out(valid_out),

    .tx_busy(tx_busy),
    .tx_data(tx_data),
    .tx_start(tx_start),

    .overflow(overflow)
);

task send_pixel;
    input [7:0] data;
    begin
        @(negedge clk);
        sobel_out = data;
        valid_out = 1'b1;

        @(negedge clk);
        valid_out = 1'b0;
    end
endtask

task check;
    input [7:0] result;
    begin
        @(posedge tx_start);
        #1;
        tx_busy = 1;
        if (tx_data !== result) begin
            error_count = error_count + 1;
        end
        #140;
        tx_busy = 0;
    end
endtask

initial begin
    sobel_out = 0;
    valid_out = 0;
    tx_busy = 1;
    rst_n = 0;

    #20;

    rst_n = 1;

    tx_busy = 1;

    @(negedge clk);

    send_pixel(8'hA5);
    send_pixel(8'h00);  
    send_pixel(8'hFF);

    tx_busy = 0;
   
    check(8'hA5);
    check(8'h00);
    check(8'hFF);

    tx_busy = 0;

    if (overflow !== 1'b0)
    error_count = error_count + 1;

    #100;
    $display("error count = %d",error_count);

    $finish;
end



endmodule