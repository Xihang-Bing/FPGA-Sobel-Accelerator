module uart_rx_top (
    input clk,
    input rst_n,
    input uart_rxd
);

(* keep = 1 *) wire [7:0] rx_data;
(* keep = 1 *) wire rx_valid;

uart_rx #(
    .CLK_FREQ(50_000_000),
    .BAUD_RATE(115200)
) u_uart_rx (
    .clk(clk),
    .rst_n(rst_n),
    .uart_rxd(uart_rxd),
    .rx_data(rx_data),
    .rx_valid(rx_valid)
);

endmodule