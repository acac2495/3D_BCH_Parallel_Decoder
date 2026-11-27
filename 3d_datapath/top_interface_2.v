`include "top_3d.v"
`include "uart_tx.v"
`include "uart_rx.v"

// PC -> UART -> cube_in -> 3D BCH decoder -> cube_out -> UART -> PC
module top_interface #(parameter RX_TIMEOUT = 8_000_000) (   // 8M cycles = 100 ms at 80 MHz
    clk, rst, done_master, leds, uart_rxd, uart_txd
);
    input  clk, rst;
    input  uart_rxd;                          // from USB-UART bridge (FPGA pin E13)
    output uart_txd;                          // to   USB-UART bridge (FPGA pin F13)
    output reg done_master;                   // 1 = last result fully sent, waiting for next vector
    output reg [7:0] leds;                    // number of vectors that decoded to all zeros

    localparam N = 15;
    localparam M = 4;
    localparam T = 2;
    localparam MAX_ITER = 5;
    localparam NUM_BYTES = (N*N*N + 7)/8;     // 422
    localparam W = NUM_BYTES*8;               // 3376 (3375 + 1 pad bit)

    // ---------------- decoder ----------------
    reg  start_3d;
    wire done_3d, fail_3d;
    wire [7:0] iters;
    wire [N*N*N-1:0] cube_out;

    reg  [W-1:0] rx_shift;                    // incoming cube: byte 0 ends up in bits [7:0]
    wire [N*N*N-1:0] cube_in = rx_shift[N*N*N-1:0];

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

    // ---------------- UART RX ----------------
    wire [7:0] rx_byte;
    wire       rx_valid;

    uart_rx #(.CLOCK_FREQ(80000000), .BAUD_RATE(115200)) UART_RX_INST (
        .clk(clk),
        .rst(rst),
        .uart_rx(uart_rxd),
        .data_out(rx_byte),
        .data_valid(rx_valid)
    );

    // ---------------- UART TX ----------------
    reg  [7:0] uart_send_data;
    reg        uart_start;
    reg        uart_sending;
    wire       uart_done;
    reg  [W-1:0] result_shift;

    uart_tx #(.CLOCK_FREQ(80000000), .BAUDRATE(115200)) UART_TX_INST (
        .clk(clk),
        .rst(rst),
        .send_data(uart_send_data),
        .start(uart_start),
        .uart_tx(uart_txd),
        .done(uart_done)
    );

    // ---------------- control FSM ----------------
    localparam ST_RX    = 0;   // collecting NUM_BYTES bytes
    localparam ST_START = 1;   // pulse start_3d
    localparam ST_WAIT  = 2;   // decoder running
    localparam ST_TX    = 3;   // sending result back

    reg [1:0] top_state;
    reg [$clog2(NUM_BYTES)-1:0] byte_idx;     // used for both RX and TX counting
    reg [$clog2(RX_TIMEOUT+1)-1:0] rx_timer;

    always @(posedge clk) begin
        uart_start <= 0;                      // default: one-cycle pulse

        if (rst) begin
            top_state    <= ST_RX;
            byte_idx     <= 0;
            rx_timer     <= 0;
            start_3d     <= 0;
            leds         <= 0;
            done_master  <= 0;
            uart_sending <= 0;
            uart_send_data <= 0;
        end
        else begin
            case (top_state)
                ST_RX : begin
                    if (rx_valid) begin
                        rx_shift    <= {rx_byte, rx_shift[W-1:8]};   // shift in at the top
                        rx_timer    <= 0;
                        done_master <= 0;
                        if (byte_idx == NUM_BYTES-1) begin
                            byte_idx  <= 0;
                            top_state <= ST_START;
                        end
                        else byte_idx <= byte_idx + 1;
                    end
                    else if (byte_idx != 0) begin
                        // partial vector: if the line goes quiet, drop it and resynchronise
                        if (rx_timer == RX_TIMEOUT-1) begin
                            byte_idx <= 0;
                            rx_timer <= 0;
                        end
                        else rx_timer <= rx_timer + 1;
                    end
                end
                ST_START : begin
                    start_3d  <= 1;
                    top_state <= ST_WAIT;
                end
                ST_WAIT : begin
                    start_3d <= 0;
                    if (done_3d) begin
                        if (~fail_3d && cube_out == 0) leds <= leds + 1;
                        result_shift <= {{(W - N*N*N){1'b0}}, cube_out};
                        byte_idx     <= 0;
                        uart_sending <= 0;
                        top_state    <= ST_TX;
                    end
                end
                ST_TX : begin
                    if (!uart_sending) begin
                        uart_send_data <= result_shift[7:0];
                        uart_start     <= 1;
                        uart_sending   <= 1;
                    end
                    else if (uart_done) begin
                        uart_sending <= 0;
                        result_shift <= result_shift >> 8;
                        byte_idx     <= byte_idx + 1;
                        if (byte_idx == NUM_BYTES-1) begin
                            byte_idx    <= 0;
                            done_master <= 1;
                            top_state   <= ST_RX;
                        end
                    end
                end
            endcase
        end
    end
endmodule