module uart_rx #(
    parameter CLKS_PER_BIT = 4
) (
    input  wire       clk,
    input  wire       rst,               // synchronous, active high
    input  wire       rx,                // asynchronous serial input, idles at 1
    output reg  [7:0] data,              // last byte received
    output reg        valid              // one-cycle pulse per good frame
);
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    localparam CW   = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;
    localparam HALF = (CLKS_PER_BIT - 1) / 2;

    // Two flip-flops bring rx into the clock domain (lesson 4.6).
    reg rx_s0, rx_s1;
    always @(posedge clk) begin
        rx_s0 <= rx;
        rx_s1 <= rx_s0;
    end

    reg [1:0]    state;
    reg [CW-1:0] cnt;
    reg [2:0]    bit_idx;
    reg [7:0]    shreg;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            data  <= 8'h00;
            valid <= 1'b0;
        end else begin
            valid <= 1'b0;
            case (state)
                IDLE: if (!rx_s1) begin                  // falling edge: start bit
                    cnt   <= {CW{1'b0}};
                    state <= START;
                end
                START: if (cnt == HALF) begin            // middle of the start bit
                    cnt     <= {CW{1'b0}};
                    bit_idx <= 3'd0;
                    state   <= rx_s1 ? IDLE : DATA;      // a glitch is not a start bit
                end else cnt <= cnt + 1'b1;
                DATA: if (cnt == CLKS_PER_BIT - 1) begin // one bit later: the middle of the next bit
                    cnt   <= {CW{1'b0}};
                    shreg <= {rx_s1,shreg[7:1]};
                    if (bit_idx == 3'd7) state <= STOP;
                    else bit_idx <= bit_idx + 1'b1;
                end else cnt <= cnt + 1'b1;
                STOP: if (cnt == CLKS_PER_BIT - 1) begin
                    if(rx_s1) begin
                    data  <= shreg; 
                    valid <= 1'b1;
                    end
                    state <= IDLE;
                end else cnt <= cnt + 1'b1;
            endcase
        end
    end
endmodule
