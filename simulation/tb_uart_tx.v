
`timescale 1ns/1ps

module tb_uart_tx;

localparam CLK_FREQ   = 50_000_000;
localparam BAUD_RATE  = 2000000;
localparam BIT_CYCLES = CLK_FREQ / BAUD_RATE;
localparam BIT_TIME   = BIT_CYCLES * 20;


reg clk = 0;
reg rst_n = 0;
reg [7:0] tx_data = 0;
reg tx_start = 0;

wire uart_txd;
wire tx_busy;

integer received_count = 0;
integer error_count = 0;
integer bit_idx;

reg [7:0] received_data;
reg [7:0] expected_data;


always #10 clk = ~clk;


uart_tx #(
    .CLK_FREQ(CLK_FREQ),
    .BAUD_RATE(BAUD_RATE)
) dut (
    .clk(clk),
    .rst_n(rst_n),
    .tx_data(tx_data),
    .tx_start(tx_start),
    .uart_txd(uart_txd),
    .tx_busy(tx_busy)
);


task send_byte;
    input [7:0] data;
    begin
        wait(tx_busy == 0);

        @(negedge clk);
        tx_data = data;
        tx_start = 1'b1;

        @(negedge clk);
        tx_start = 1'b0;

        wait(tx_busy == 0);
    end
endtask


initial begin
    wait(rst_n == 1'b1);

    forever begin

        @(negedge uart_txd);

        #(BIT_TIME / 2);

        if (uart_txd !== 1'b0) begin
            $display("ERROR: Invalid START bit");
            error_count = error_count + 1;
        end

        for (bit_idx = 0; bit_idx < 8; bit_idx = bit_idx + 1) begin
            #(BIT_TIME);

            received_data[bit_idx] = uart_txd;

            if (tx_busy !== 1'b1) begin
                $display("ERROR: tx_busy low during DATA bit %0d", bit_idx);
                error_count = error_count + 1;
            end
        end

        #(BIT_TIME);

        if (uart_txd !== 1'b1) begin
            $display("ERROR: Invalid STOP bit");
            error_count = error_count + 1;
        end

        if (tx_busy !== 1'b1) begin
            $display("ERROR: tx_busy low during STOP");
            error_count = error_count + 1;
        end

        case (received_count)
            0: expected_data = 8'hA5;
            1: expected_data = 8'h00;
            2: expected_data = 8'hFF;
            default: expected_data = 8'hxx;
        endcase

        if (received_count >= 3) begin
            $display("ERROR: Unexpected byte = %02h", received_data);
            error_count = error_count + 1;
        end
        else if (received_data !== expected_data) begin
            $display(
                "ERROR: Byte %0d expected=%02h actual=%02h",
                received_count,
                expected_data,
                received_data
            );
            error_count = error_count + 1;
        end
        else begin
            $display(
                "PASS: Byte %0d = %02h",
                received_count,
                received_data
            );
        end

        received_count = received_count + 1;
    end
end

initial begin
    rst_n = 0;

    repeat(5) @(negedge clk);
    rst_n = 1;

    repeat(2) @(negedge clk);

    if (uart_txd !== 1'b1 || tx_busy !== 1'b0) begin
        $display("ERROR: Invalid IDLE state");
        error_count = error_count + 1;
    end

    send_byte(8'hA5);
    send_byte(8'h00);
    send_byte(8'hFF);

    repeat(3) @(negedge clk);

    if (uart_txd !== 1'b1 || tx_busy !== 1'b0) begin
        $display("ERROR: TX did not return to IDLE");
        error_count = error_count + 1;
    end

    $display("--------------------------------");
    $display("received_count = %0d", received_count);
    $display("error_count    = %0d", error_count);

    if (received_count == 3 && error_count == 0)
        $display("UART_TX TEST PASSED");
    else
        $display("UART_TX TEST FAILED");

    $finish;
end

initial begin
    #2_000_000;
    $display("ERROR: Simulation timeout");
    $finish;
end

endmodule
