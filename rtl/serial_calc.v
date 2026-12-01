module serial_calc #(
    parameter CLKS_PER_BIT  = 104,         // clock / baud rate: 12 MHz / 115200
    parameter TIMEOUT_STEPS = 200,         // a started command must be complete
    parameter TIMEOUT_DIV   = 120_000,     //   within STEPS * DIV cycles (2 s at 12 MHz)
    parameter STATUS_W      = 24,
    parameter STATUS_PERIOD = 12_000_000   // cycles between status frames (1 s at 12 MHz)
) (
    input  wire       clk,
    input  wire       rst,                 // synchronous, active high
    input  wire       rx,                  // serial input from the host
    output wire       tx,                  // serial output to the host
    input  wire       status_en,           // 1: send a status frame every STATUS_PERIOD cycles
    output reg  [3:0] led                  // flags of the last result
);
    localparam [7:0] TAG_RESULT = "=", TAG_ERROR = "!", TAG_STATUS = "S";
    localparam [7:0] ERR_OP = 8'd1, ERR_TIMEOUT = 8'd2;
    localparam [7:0]          TIMEOUT_LOAD = TIMEOUT_STEPS;   // the parameters at the widths
    localparam [STATUS_W-1:0] STATUS_CYCLES = STATUS_PERIOD;  // of the ports they drive

    // ---- Step 1: received bytes wait in a FIFO ---------------------------
    wire [7:0] rx_data;
    wire       rx_valid;
    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst(rst), .rx(rx), .data(rx_data), .valid(rx_valid)
    );

    wire [7:0] rx_byte;                    // the oldest byte not read yet
    wire       rx_empty, rx_full;
    wire [3:0] rx_level;
    wire       rx_pop;                     // driven by the command FSM (step 2)
    fifo #(.W(8), .AW(3)) u_rx_fifo (
        .clk(clk), .rst(rst), .push(rx_valid), .din(rx_data), .pop(rx_pop),
        .dout(rx_byte), .full(rx_full), .empty(rx_empty), .level(rx_level)
    );

    // ---- Step 2: the command FSM collects op, a and b --------------------
    localparam S_OP = 3'd0, S_A = 3'd1, S_B = 3'd2, S_EXEC = 3'd3, S_REPLY = 3'd4;
    reg  [2:0] state;
    reg  [7:0] op, a, b;
    wire       collecting = (state == S_OP) || (state == S_A) || (state == S_B);
    assign rx_pop = collecting && !rx_empty;

    wire       timeout;                    // from the timer (step 4)
    wire [3:0] gnt;                        // from the arbiter (step 6)
    reg [23:0] reply;                      // the answer frame, sent as master 0 (step 3)
    reg  [7:0] results;                    // "=" frames sent so far

    // ---- Step 3: the ALU computes, the reply waits for its grant ----------
    wire [7:0] y;
    wire       carry, zero, negative, overflow;
    alu #(.W(8)) u_alu (
        .a(a), .b(b), .op(op[2:0]),
        .y(y), .carry(carry), .zero(zero), .negative(negative), .overflow(overflow)
    );

    always @(posedge clk) begin
        if (rst) begin
            state   <= S_OP;
            results <= 8'd0;
            led     <= 4'b0000;
        end else begin
            case (state)
                S_OP: if (rx_pop) begin op <= rx_byte; state <= S_A; end
                S_A: if (rx_pop) begin
                    a     <= rx_byte;
                    state <= S_B;
                end else if (timeout) begin
                    reply <= {TAG_ERROR, ERR_TIMEOUT, 8'h00};
                    state <= S_REPLY;
                end
                S_B: if (rx_pop) begin
                    b     <= rx_byte;
                    state <= S_EXEC;
                end else if (timeout) begin
                    reply <= {TAG_ERROR, ERR_TIMEOUT, 8'h00};
                    state <= S_REPLY;
                end
                S_EXEC: begin                  // a, b and op are stored: the ALU output is valid
                    if (op > 8'd7) begin
                        reply <= {TAG_ERROR, ERR_OP, 8'h00};
                    end else begin
                        reply   <= {TAG_RESULT, y, 4'b0000, overflow, negative, zero, carry};
                        led     <= {overflow, negative, zero, carry};
                        results <= results + 8'd1;
                    end
                    state <= S_REPLY;
                end
                S_REPLY: if (gnt[0]) state <= S_OP;   // the frame is on the bus this cycle
                default: state <= S_OP;
            endcase
        end
    end

    // ---- Step 4: the timer catches a command that stops halfway ----------
    wire timer_done;
    timer #(.W(8), .DIV(TIMEOUT_DIV)) u_timeout (
        .clk(clk), .rst(rst),
        .start(rx_pop && (state == S_OP || state == S_A)), .load(TIMEOUT_LOAD),
        .count(), .busy(), .done(timer_done)
    );
    assign timeout = timer_done;

    // ---- Step 5: tick_gen paces the status frames ------------------------
    wire status_tick;
    tick_gen #(.W(STATUS_W)) u_status_tick (
        .clk(clk), .rst(rst), .en(status_en),
        .period(STATUS_CYCLES), .tick(status_tick)
    );

    reg status_pending;                    // a status frame is due
    always @(posedge clk) begin
        if (rst)              status_pending <= 1'b0;
        else if (gnt[1])      status_pending <= 1'b0;
        else if (status_tick) status_pending <= 1'b1;
    end
    wire [23:0] status = {TAG_STATUS, 4'b0000, rx_level, results};

    // ---- Step 6: the arbiter shares the TX FIFO between the sources ------
    wire [23:0] tx_frame;
    wire        tx_empty, tx_full;
    wire  [2:0] tx_level;
    wire        tx_room = (tx_level <= 3'd2);
    wire  [3:0] req;
    assign req[0] = (state == S_REPLY) && !gnt[0] && tx_room;
    assign req[1] = status_pending     && !gnt[1] && tx_room;
    assign req[3:2] = 2'b00;               // free for more sources

    rr_arbiter #(.N(4)) u_arbiter (.clk(clk), .rst(rst), .req(req), .gnt(gnt));

    wire [23:0] bus;
    wire        bus_valid;
    bus_mux #(.W(24)) u_bus (
        .gnt(gnt), .m_data({24'h000000, 24'h000000, status, reply}),
        .bus(bus), .bus_valid(bus_valid)
    );

    wire tx_pop;
    fifo #(.W(24), .AW(2)) u_tx_fifo (
        .clk(clk), .rst(rst), .push(bus_valid), .din(bus), .pop(tx_pop),
        .dout(tx_frame), .full(tx_full), .empty(tx_empty), .level(tx_level)
    );

    // ---- Step 7: the TX feeder sends each frame as three bytes -----------
    reg  [1:0] tx_idx;
    wire       tx_busy;
    wire       tx_start = !tx_empty && !tx_busy;
    assign tx_pop = tx_start && (tx_idx == 2'd2);

    reg [7:0] tx_byte;
    always @(*) begin
        case (tx_idx)
            2'd0:    tx_byte = tx_frame[23:16];
            2'd1:    tx_byte = tx_frame[15:8];
            2'd2:    tx_byte = tx_frame[7:0];
            default: tx_byte = 8'h00;
        endcase
    end

    always @(posedge clk) begin
        if (rst)          tx_idx <= 2'd0;
        else if (tx_start) tx_idx <= (tx_idx == 2'd2) ? 2'd0 : tx_idx + 2'd1;
    end

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst(rst), .start(tx_start), .data(tx_byte),
        .tx(tx), .busy(tx_busy)
    );
endmodule
