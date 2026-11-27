module bram_for_uart #(parameter N = 15) (clk, rst, we, cube_store);
    input clk, rst, we;
    input [N*N*N-1:0] cube_store;

    localparam NUM_BYTES = (N*N*N)/8;
    
    (* ram_style = "block" *) reg [7:0] bram [0:NUM_BYTES-1];

    integer i;

    always @(posedge clk) begin
        if(rst) begin
            for(i = 0; i < NUM_BYTES; i = i + 1) begin
                bram[i] <= 8'b0;
            end
        end
        else if(we) begin
            for(i = 0; i < NUM_BYTES; i = i + 1) begin
                bram[i] <= cube_store[i*8 +: 8];
            end
        end
    end
endmodule