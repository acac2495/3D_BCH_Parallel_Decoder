// 8N1 UART receiver. data_valid pulses for one clock when a byte with a good stop bit is received.
module uart_rx #(parameter CLOCK_FREQ = 80000000, BAUD_RATE = 115200) (
    input            clk,
    input            rst,
    input            uart_rx,          // asynchronous serial input from the pin
    output reg [7:0] data_out,
    output reg       data_valid
);

    localparam BIT_PERIOD = CLOCK_FREQ / BAUD_RATE;

    // 2-flop synchronizer: the pin is asynchronous to clk
    (* ASYNC_REG = "TRUE" *) reg rx_meta;
    (* ASYNC_REG = "TRUE" *) reg rx_sync;
    always @(posedge clk) begin
        rx_meta <= uart_rx;
        rx_sync <= rx_meta;
    end

    reg [7:0] data_buffer;
    reg [2:0] bit_count;
    reg [$clog2(BIT_PERIOD)-1:0] clk_count;

    localparam IDLE       = 0;
    localparam START_WAIT = 1;   // wait half a bit: now in the middle of the start bit
    localparam DATA_BITS  = 2;   // each bit: wait one full bit, then sample (= middle of that bit)
    localparam STOP_BIT   = 3;
    reg [1:0] state;

    always @(posedge clk) begin
        data_valid <= 0;                         // default: one-cycle pulse
        if (rst) begin
            data_out    <= 0;
            data_buffer <= 0;
            bit_count   <= 0;
            clk_count   <= 0;
            state       <= IDLE;
        end
        else begin
            case (state)
                IDLE : begin
                    bit_count <= 0;
                    clk_count <= 0;
                    if (~rx_sync) begin          // falling edge: start bit begins
                        state <= START_WAIT;
                    end
                end
                START_WAIT : begin
                    if (clk_count < BIT_PERIOD/2 - 1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count <= 0;
                        if (~rx_sync) state <= DATA_BITS;   // still low at mid-bit: real start bit
                        else          state <= IDLE;        // glitch: ignore
                    end
                end
                DATA_BITS : begin
                    if (clk_count < BIT_PERIOD - 1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count   <= 0;
                        data_buffer <= {rx_sync, data_buffer[7:1]};   // LSB first
                        bit_count   <= bit_count + 1;
                        if (bit_count == 7) state <= STOP_BIT;
                    end
                end
                STOP_BIT : begin
                    if (clk_count < BIT_PERIOD - 1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count <= 0;
                        state     <= IDLE;
                        if (rx_sync) begin                // good stop bit
                            data_out   <= data_buffer;
                            data_valid <= 1;
                        end
                    end
                end
            endcase
        end
    end
endmodule