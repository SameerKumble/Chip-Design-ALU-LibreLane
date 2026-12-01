module uart_tx #(
    parameter CLKS_PER_BIT = 4           // clock cycles per bit on the line
) (
    input  wire       clk,
    input  wire       rst,               // synchronous, active high
    input  wire       start,             // send `data`; ignored while busy
    input  wire [7:0] data,
    output reg        tx,                // idles at 1
    output wire       busy
);
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    localparam CW = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;

    reg [1:0]    state;
    reg [CW-1:0] clk_cnt;               // position inside the current bit
    reg [2:0]    bit_idx;               // which data bit is on the line
    reg [7:0]    shreg;                 // data, shifted out LSB first
    wire         bit_end = (clk_cnt == CLKS_PER_BIT - 1);

    assign busy = (state != IDLE);

    always @(posedge clk) begin
        if (rst) begin
            state   <= IDLE;
            tx      <= 1'b1;
            clk_cnt <= {CW{1'b0}};
            bit_idx <= 3'd0;
        end else begin
            clk_cnt <= bit_end ? {CW{1'b0}} : clk_cnt + 1'b1;
            case (state)
                IDLE: begin
                    clk_cnt <= {CW{1'b0}};
                    if (start) begin
                        shreg <= data;
                        tx    <= 1'b0;                  // start bit
                        state <= START;
                    end
                end
                // TODO START: after one bit time, put data bit 0 on tx
                START: begin
                    if(bit_end) begin
                    tx <= shreg;
                    shreg <= shreg >> 1'b1;
                    bit_idx <= 3'd0;
                    state <= DATA;
                    end
                end
                // TODO DATA:  after each bit time, the next bit; after bit 7, the stop bit
                DATA: begin
                    if(bit_end) begin
                        if(bit_idx == 3'd7) begin
                    tx = 1'b1;
                    state <= STOP;
                        end else begin
                            tx <= shreg;
                            shreg <= shreg >> 1'b1;
                            bit_idx <= bit_idx + 3'd1;
                        end
                    end
                end
                // TODO STOP:  after one bit time, back to IDLE
                        STOP: begin
                            if(bit_end) begin
                                state <= IDLE;
                            end
                        end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
