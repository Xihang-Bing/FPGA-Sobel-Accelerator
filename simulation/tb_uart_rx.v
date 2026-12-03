`timescale 1ns/1ps

module tb_uart_rx;

localparam BIT_TIME = 8681;
reg clk = 0;
reg rst_n;
reg uart_rxd;

wire [7:0] rx_data;
wire rx_valid;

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

    $finish;

end

always @(posedge clk) begin
    if (rx_valid) begin
        $display("Time=%0t, rx_data=%h", $time, rx_data);
    end
end

endmodule