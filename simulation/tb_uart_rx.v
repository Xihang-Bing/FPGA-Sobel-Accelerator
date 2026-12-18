`timescale 1ns/1ps

module tb_uart_rx;

localparam BIT_TIME = 500;
reg clk = 0;
reg rst_n;
reg uart_rxd;

wire [7:0] rx_data;
wire rx_valid;
integer count = 0;
integer error_count = 0;
reg [7:0] expected [0:3];

always #10 clk = ~clk;

uart_rx dut (
    .clk(clk),
    .rst_n(rst_n),
    .uart_rxd(uart_rxd),
    .rx_data(rx_data),
    .rx_valid(rx_valid)
);

task send_byte;
    input [7:0] data;
    integer i;
    begin
        uart_rxd = 0;
        #(BIT_TIME);
        for (i=0; i<8; i = i + 1) begin
            uart_rxd = data[i];
            #(BIT_TIME);
        end
        uart_rxd = 1;
        #(BIT_TIME);
    end
endtask

initial begin
    expected[0] = 8'hA5;
    expected[1] = 8'h00;
    expected[2] = 8'hFF;
    expected[3] = 8'h96;
    uart_rxd = 1;
    rst_n = 0;
    #22;
    rst_n = 1;

    uart_rxd = 1;

    #100;

    send_byte(8'hA5);
    send_byte(8'h00);
    send_byte(8'hFF);
    send_byte(8'h96);

    #100;

    if (count != 4) begin
        error_count = error_count + 1;
        $display("Expected 4 UART bytes, saw %0d", count);
    end
    $display("error_count=%0d", error_count);
    $finish;

end

always @(posedge clk) begin
    if (rst_n && rx_valid) begin
        if (count >= 4 || rx_data !== expected[count]) begin
            error_count = error_count + 1;
            $display("UART byte mismatch at %0d: %h", count, rx_data);
        end
        count = count + 1;
        $display("Time=%0t, rx_data=%h", $time, rx_data);
    end
end

endmodule