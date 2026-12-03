
module sobel_uart_bridge (
    input clk,
    input rst_n,

    input [7:0] sobel_out,
    input valid_out,

    input tx_busy,
    output reg [7:0] tx_data,
    output reg tx_start,

    output reg overflow
);

reg [7:0] fifo [0:3];
reg [1:0] wr_ptr;
reg [1:0] rd_ptr;
reg [2:0] fifo_count;

wire do_read;
wire do_write;

assign do_read = (fifo_count != 0) && !tx_busy && !tx_start;

assign do_write = valid_out && ((fifo_count < 4) || do_read);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_ptr <= 0;
        rd_ptr <= 0;
        fifo_count <= 0;
        tx_data <= 0;
        tx_start <= 0;
        overflow <= 0;
    end
    else begin
        tx_start <= 1'b0;
        if (do_write) begin
            fifo[wr_ptr] <= sobel_out;
            wr_ptr <= wr_ptr + 1'b1;

        end
        else if (valid_out) begin
            overflow = 1'b1;
        end
        if (do_read) begin
            tx_data <= fifo[rd_ptr];
            rd_ptr <= rd_ptr + 1'b1;
            tx_start <= 1'b1;
        end
        case ({do_write, do_read})
            2'b01: begin
                fifo_count <= fifo_count - 1;
            end

            2'b10: begin
                fifo_count <= fifo_count + 1;
            end

            default: ;
        endcase
    end
end




endmodule
