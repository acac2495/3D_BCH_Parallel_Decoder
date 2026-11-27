`include "top_3d.v"
`include "synchronizer.v"
`include "debouncer.v"
`include "uart_tx.v"

module top_interface(clk, rst, start_master, done_master, leds, uart_txd);
    input clk, rst, start_master;
    output reg done_master;
    output reg [7:0] leds;
    output uart_txd;                          // serial output -> FPGA pin F13 (USB-UART bridge)

    localparam N = 15;
    localparam M = 4;
    localparam T = 2;
    localparam MAX_ITER = 5;
    localparam NUM_VECTORS = 5;
    localparam NUM_BYTES = (N*N*N + 7)/8;     // 422 (rounded UP; 3375 bits need 422 bytes)

    (* rom_style = "block" *) reg [N*N*N-1:0] cube_in_mem [0:NUM_VECTORS-1];
    reg [N*N*N-1:0] cube_in;
    reg [3:0] vector_idx;

    reg start_3d;
    wire done_3d, fail_3d;
    wire [7:0] iters;
    wire [N*N*N-1:0] cube_out;

    wire start_master_sync;
    wire start_master_btn;
    wire start_master_pulse;

    synchronizer SYNC_START_MASTER (
        .clk(clk),
        .rst(rst),
        .in_sig(start_master),
        .out_sig(start_master_sync)
    );

    debouncer #(.STABLE_CYCLES(1_600_000)) DEBOUNCE_START_MASTER (
        .clk(clk),
        .rst(rst),
        .in_sig(start_master_sync),
        .out_sig(start_master_btn),
        .rise(start_master_pulse)
    );

    top_3d #(.N(N), .M(M), .T(T), .MAX_ITER(MAX_ITER)) TOP_3D_INST (
        .clk(clk),
        .rst(rst),
        .start_3d(start_3d),
        .cube_in(cube_in),
        .done_3d(done_3d),
        .fail_3d(fail_3d),
        .iters(iters),
        .cube_out(cube_out)
    );

    // ---------------- UART ----------------
    reg  [7:0] uart_send_data;
    reg        uart_start;                    // one-cycle pulse
    reg        uart_sending;                  // a byte is in flight
    wire       uart_done;                     // one-cycle pulse: byte finished
    reg  [$clog2(NUM_BYTES)-1:0] uart_byte_idx;
    reg  [NUM_BYTES*8-1:0] result_shift;      // result cube, shifted right 8 bits per byte sent

    uart_tx #(.CLOCK_FREQ(80000000), .BAUDRATE(115200)) UART_TX_INST (
        .clk(clk),
        .rst(rst),
        .send_data(uart_send_data),
        .start(uart_start),
        .uart_tx(uart_txd),
        .done(uart_done)
    );

    initial begin
        $readmemh("cube_in_vectors.hex", cube_in_mem);
    end

    localparam TOP_IDLE = 0;
    localparam TOP_START = 1;
    localparam TOP_WAIT = 2;
    localparam TOP_UART = 3;
    localparam TOP_BUFFER = 4;
    reg [2:0] top_state;

    always @(posedge clk) begin
        uart_start <= 0;                      // default: pulse only when set below

        if(rst) begin
            top_state <= TOP_IDLE;
            vector_idx <= 0;
            start_3d <= 0;
            leds <= 0;
            done_master <= 0;

            uart_sending <= 0;
            uart_send_data <= 0;
            uart_byte_idx <= 0;
            result_shift <= 0;
        end
        else begin
            case(top_state)
                TOP_IDLE : begin
                    if(start_master_pulse) begin
                        top_state <= TOP_START;
                        start_3d <= 0;
                        leds <= 0;
                        vector_idx <= 0;
                        done_master <= 0;
                    end
                end
                TOP_START : begin
                    cube_in <= cube_in_mem[vector_idx];
                    start_3d <= 1;
                    top_state <= TOP_WAIT;
                    vector_idx <= vector_idx + 1;
                end
                TOP_WAIT : begin
                    start_3d <= 0;
                    if(done_3d) begin
                        if(~fail_3d && cube_out == 0) begin
                            leds <= leds + 1;
                        end
                        result_shift <= {{(NUM_BYTES*8 - N*N*N){1'b0}}, cube_out};
                        uart_byte_idx <= 0;
                        uart_sending <= 0;
                        top_state <= TOP_UART;
                    end
                end
                TOP_UART : begin
                    if(!uart_sending) begin
                        // launch next byte
                        uart_send_data <= result_shift[7:0];
                        uart_start <= 1;
                        uart_sending <= 1;
                    end
                    else if(uart_done) begin
                        // byte finished: move to the next one
                        uart_sending <= 0;
                        result_shift <= result_shift >> 8;
                        uart_byte_idx <= uart_byte_idx + 1;
                        if(uart_byte_idx == NUM_BYTES-1) begin
                            top_state <= TOP_BUFFER;
                        end
                    end
                end
                TOP_BUFFER : begin
                    if (vector_idx == NUM_VECTORS) begin
                        done_master <= 1;
                        top_state <= TOP_IDLE;
                    end
                    else begin
                        if(start_master_pulse) begin
                            top_state <= TOP_START;
                        end
                    end
                end
            endcase
        end
    end

endmodule