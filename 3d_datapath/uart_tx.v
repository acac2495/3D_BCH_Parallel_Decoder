// 8N1 UART transmitter. Pulse `start` for one clock with send_data valid.
// `done` pulses for one clock when the stop bit has finished (ready for the next byte).
module uart_tx #(parameter CLOCK_FREQ = 80000000, BAUDRATE = 115200) (
    input        clk,
    input        rst,
    input  [7:0] send_data,
    input        start,
    output reg   uart_tx,
    output reg   done
);

    localparam BIT_PERIOD = CLOCK_FREQ / BAUDRATE;

    reg [7:0] data_buffer;
    reg [2:0] bit_count;
    reg [$clog2(BIT_PERIOD)-1:0] clk_count;

    localparam IDLE      = 0;
    localparam START_BIT = 1;
    localparam DATA_BITS = 2;
    localparam STOP_BIT  = 3;
    reg [1:0] state;

    always @(posedge clk) begin
        done <= 0;                              // default: one-cycle pulse
        if (rst) begin
            uart_tx   <= 1;
            bit_count <= 0;
            clk_count <= 0;
            state     <= IDLE;
        end
        else begin
            case (state)
                IDLE : begin
                    uart_tx   <= 1;
                    bit_count <= 0;
                    clk_count <= 0;
                    if (start) begin
                        data_buffer <= send_data;
                        state       <= START_BIT;
                    end
                end
                START_BIT : begin
                    uart_tx <= 0;
                    if (clk_count < BIT_PERIOD-1) clk_count <= clk_count + 1;
                    else begin
                        clk_count <= 0;
                        state     <= DATA_BITS;
                    end
                end
                DATA_BITS : begin
                    uart_tx <= data_buffer[bit_count];
                    if (clk_count < BIT_PERIOD-1) clk_count <= clk_count + 1;
                    else begin
                        clk_count <= 0;
                        if (bit_count < 7) bit_count <= bit_count + 1;
                        else begin
                            bit_count <= 0;
                            state     <= STOP_BIT;
                        end
                    end
                end
                STOP_BIT : begin
                    uart_tx <= 1;
                    if (clk_count < BIT_PERIOD-1) clk_count <= clk_count + 1;
                    else begin
                        clk_count <= 0;
                        done      <= 1;
                        state     <= IDLE;
                    end
                end
            endcase
        end
    end
endmodule