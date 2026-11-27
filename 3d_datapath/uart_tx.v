module uart_tx #(parameter CLOCK_FREQ = 80000000, BAUDRATE = 115200) (clk, rst, send_data, uart_tx, start, cont);

    localparam BIT_PERIOD = CLOCK_FREQ / BAUDRATE;

    input clk, rst;
    input [7:0] send_data;
    input start, cont;

    output reg uart_tx;

    reg [7:0] data_buffer;
    reg [2:0] bit_count;
    reg [$clog2(BIT_PERIOD)-1:0] clk_count;

    localparam IDLE = 0;
    localparam START_BIT = 1;
    localparam DATA_BITS = 2;
    localparam STOP_BIT = 3;
    reg [2:0] state;

    always @(posedge clk) begin
        if(rst) begin
            uart_tx <= 1; 
            bit_count <= 0;
            clk_count <= 0;
            state <= IDLE;
        end
        else begin
            case(state)
                IDLE : begin
                    uart_tx <= 1; 
                    bit_count <= 0;
                    clk_count <= 0;
                    if(start) begin
                        state <= START_BIT;
                        data_buffer <= send_data;
                    end
                end
                START_BIT : begin
                    uart_tx <= 0; 
                    if(clk_count < BIT_PERIOD-1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count <= 0;
                        state <= DATA_BITS;
                    end
                end
                DATA_BITS : begin
                    uart_tx <= data_buffer[bit_count];
                    if(clk_count < BIT_PERIOD-1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count <= 0;
                        if(bit_count < 7) begin
                            bit_count <= bit_count + 1;
                        end
                        else begin
                            bit_count <= 0;
                            state <= STOP_BIT;
                        end
                    end
                end
                STOP_BIT : begin
                    uart_tx <= 1; 
                    if(clk_count < BIT_PERIOD-1) begin
                        clk_count <= clk_count + 1;
                    end
                    else begin
                        clk_count <= 0;
                        if(cont) begin
                            state <= START_BIT;
                            data_buffer <= send_data;
                        end
                        else begin
                            state <= IDLE;
                        end
                    end
                end
            endcase
        end
    end
endmodule