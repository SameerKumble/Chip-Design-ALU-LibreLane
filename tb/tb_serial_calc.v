`timescale 1ns/1ns
// tb_serial_calc: tests the whole serial calculator through its two wires,
// like a host on the other end of the cable. It sends commands on rx,
// decodes every frame that comes back on tx, and compares each reply with a
// reference model of the ALU. Prints one ERROR line per problem and PASSED
// or FAILED at the end.
module tb_serial_calc;
    localparam CPB            = 8;     // clock cycles per bit (a fast baud rate for simulation)
    localparam TIMEOUT_STEPS  = 8;
    localparam TIMEOUT_DIV    = 40;    // timeout: 8 * 40 = 320 cycles, four byte times
    localparam STATUS_PERIOD  = 2000;  // a status frame every 2000 cycles while enabled
    localparam BYTE_CYCLES    = 10 * CPB;

    reg  clk = 0, rst = 1, rx = 1, status_en = 0;
    wire tx;
    wire [3:0] led;

    serial_calc #(
        .CLKS_PER_BIT(CPB), .TIMEOUT_STEPS(TIMEOUT_STEPS), .TIMEOUT_DIV(TIMEOUT_DIV),
        .STATUS_W(16), .STATUS_PERIOD(STATUS_PERIOD)
    ) dut (
        .clk(clk), .rst(rst), .rx(rx), .tx(tx), .status_en(status_en), .led(led)
    );

    always #5 clk = ~clk;

    integer errors = 0;

    // ---- Reference model: what the ALU of stage P1 computes --------------
    // Returns {y, flags} with flags = {4'b0, overflow, negative, zero, carry}.
    function [15:0] alu_model(input [7:0] op, input [7:0] x, input [7:0] z);
        reg [8:0] wide;
        reg [7:0] r;
        reg       c, v;
        begin
            c = 1'b0;
            v = 1'b0;
            case (op[2:0])
                3'd0: begin wide = x + z; r = wide[7:0]; c = wide[8]; v = (x[7] == z[7]) && (r[7] != x[7]); end
                3'd1: begin wide = x - z; r = wide[7:0]; c = wide[8]; v = (x[7] != z[7]) && (r[7] != x[7]); end
                3'd2: r = x & z;
                3'd3: r = x | z;
                3'd4: r = x ^ z;
                3'd5: begin r = {x[6:0], 1'b0}; c = x[7]; end
                3'd6: begin r = {1'b0, x[7:1]}; c = x[0]; end
                default: r = z;
            endcase
            alu_model = {r, 4'b0000, v, r[7], (r == 8'd0), c};
        end
    endfunction

    // ---- Host side, sending: one 8N1 frame per byte on rx ----------------
    task send_byte(input [7:0] value);
        integer i;
        begin
            rx = 1'b0;                                  // start bit
            repeat (CPB) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin         // data, lowest bit first
                rx = value[i];
                repeat (CPB) @(posedge clk);
            end
            rx = 1'b1;                                  // stop bit
            repeat (CPB) @(posedge clk);
        end
    endtask

    // Expected answers, in the order the commands were sent.
    reg [23:0] expected [0:255];
    integer    n_expected = 0;
    integer    n_results = 0;                           // "=" replies among them

    task command(input [7:0] op, input [7:0] x, input [7:0] z);
        reg [15:0] m;
        begin
            send_byte(op);
            send_byte(x);
            send_byte(z);
            m = alu_model(op, x, z);
            expected[n_expected] = (op > 8'd7) ? {"!", 8'd1, 8'd0} : {"=", m};
            n_expected = n_expected + 1;
            if (op <= 8'd7) n_results = n_results + 1;
        end
    endtask

    // ---- Host side, receiving: decode tx in the middle of every bit ------
    reg  [7:0] got_byte;
    reg [23:0] frame;
    integer    frame_bytes = 0;
    reg [23:0] replies [0:255];                         // "=" and "!" frames
    integer    n_replies = 0;
    integer    n_status = 0;
    reg  [7:0] last_status_count = 0;
    integer    last_status_at = 0;
    integer    k;

    integer cycle = 0;                                  // clock cycles since the start
    always @(posedge clk) cycle = cycle + 1;

    always begin
        @(negedge tx);
        repeat (CPB / 2) @(posedge clk);                // middle of the start bit
        if (tx !== 1'b0) begin
            $display("ERROR @%0t: a glitch on tx, not a start bit", $time);
            errors = errors + 1;
        end else begin
            for (k = 0; k < 8; k = k + 1) begin
                repeat (CPB) @(posedge clk);
                got_byte[k] = tx;
            end
            repeat (CPB) @(posedge clk);                // middle of the stop bit
            if (tx !== 1'b1) begin
                $display("ERROR @%0t: tx frame without a stop bit", $time);
                errors = errors + 1;
            end
            frame = {frame[15:0], got_byte};
            frame_bytes = frame_bytes + 1;
            if (frame_bytes == 3) begin                 // a complete message
                frame_bytes = 0;
                if (frame[23:16] == "S") begin
                    if (n_status > 0 && cycle - last_status_at < STATUS_PERIOD / 4) begin
                        $display("ERROR: two status frames only %0d cycles apart (one was sent twice?)", cycle - last_status_at);
                        errors = errors + 1;
                    end
                    last_status_at = cycle;
                    n_status = n_status + 1;
                    if (frame[15:8] > 8'd8) begin
                        $display("ERROR: status frame says %0d bytes wait in an 8-byte FIFO", frame[15:8]);
                        errors = errors + 1;
                    end
                    if (frame[7:0] < last_status_count) begin
                        $display("ERROR: the result count in the status frames went down (%0d after %0d)", frame[7:0], last_status_count);
                        errors = errors + 1;
                    end
                    last_status_count = frame[7:0];
                end else if (frame[23:16] == "=" || frame[23:16] == "!") begin
                    replies[n_replies] = frame;
                    n_replies = n_replies + 1;
                end else begin
                    $display("ERROR: a frame with the unknown tag %h (frame %h)", frame[23:16], frame);
                    errors = errors + 1;
                end
            end
        end
    end

    // Wait until every expected reply has arrived (or report that it did not).
    task wait_replies;
        integer cycles;
        begin
            cycles = 0;
            while (n_replies < n_expected && cycles < 200 * BYTE_CYCLES) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            if (n_replies < n_expected) begin
                $display("ERROR: %0d replies expected, only %0d arrived", n_expected, n_replies);
                errors = errors + 1;
                n_replies = n_expected;                 // keep the comparison below aligned
            end
        end
    endtask

    // Compare the replies that arrived with the expected ones.
    integer checked = 0;
    task check_replies;
        begin
            while (checked < n_expected) begin
                if (replies[checked] !== expected[checked]) begin
                    $display("ERROR: reply %0d is %h, expected %h", checked, replies[checked], expected[checked]);
                    errors = errors + 1;
                end
                checked = checked + 1;
            end
        end
    endtask

    integer i, before;
    reg [7:0] r_op, r_a, r_b;
    initial begin
        $dumpfile("build/tb_serial_calc.vcd");
        $dumpvars(0, tb_serial_calc);

        repeat (4) @(posedge clk);
        rst = 0;

        // 1. Quiet after reset: nothing is sent without a command.
        repeat (3 * BYTE_CYCLES) @(posedge clk);
        if (n_replies != 0 || frame_bytes != 0) begin
            $display("ERROR: the system sent something without being asked");
            errors = errors + 1;
        end

        // 2. Every operation once, with values that set the flags.
        command(8'd0, 8'd200, 8'd100);                  // ADD with carry
        command(8'd0, 8'd100, 8'd100);                  // ADD with signed overflow
        command(8'd1, 8'd3,   8'd5);                    // SUB with borrow
        command(8'd1, 8'd128, 8'd1);                    // SUB with signed overflow
        command(8'd2, 8'hcc,  8'haa);                   // AND
        command(8'd3, 8'hcc,  8'haa);                   // OR
        command(8'd4, 8'h5a,  8'h5a);                   // XOR, zero
        command(8'd5, 8'h81,  8'h00);                   // SHL, the bit shifted out in carry
        command(8'd6, 8'h81,  8'h00);                   // SHR
        command(8'd7, 8'h11,  8'h9c);                   // PASS b
        wait_replies;
        check_replies;
        if (led !== 4'b0100) begin                      // flags of PASS 9c: negative
            $display("ERROR: led shows %b after the last result, expected 0100", led);
            errors = errors + 1;
        end

        // 3. Fifty random commands, back to back.
        for (i = 0; i < 50; i = i + 1) begin
            r_op = $random % 8;
            r_a  = $random;
            r_b  = $random;
            command({5'd0, r_op[2:0]}, r_a, r_b);
        end
        wait_replies;
        check_replies;

        // 4. Unknown operations are answered with "!" 1, and nothing else changes.
        command(8'd8,   8'd1, 8'd2);
        command(8'hff,  8'd1, 8'd2);
        command(8'd0,   8'd1, 8'd2);
        wait_replies;
        check_replies;

        // 5. A command that stops halfway is dropped after the timeout.
        send_byte(8'd0);                                // op and a, then silence
        send_byte(8'd7);
        expected[n_expected] = {"!", 8'd2, 8'd0};
        n_expected = n_expected + 1;
        repeat (TIMEOUT_STEPS * TIMEOUT_DIV + 6 * BYTE_CYCLES) @(posedge clk);
        send_byte(8'd1);                                // only op, then silence
        expected[n_expected] = {"!", 8'd2, 8'd0};
        n_expected = n_expected + 1;
        repeat (TIMEOUT_STEPS * TIMEOUT_DIV + 6 * BYTE_CYCLES) @(posedge clk);
        command(8'd0, 8'd20, 8'd22);                    // the next command starts fresh
        wait_replies;
        check_replies;

        // 6. Status frames share the transmitter with the replies.
        before = n_status;
        status_en = 1;
        for (i = 0; i < 30; i = i + 1) begin
            r_op = $random % 8;
            r_a  = $random;
            r_b  = $random;
            command({5'd0, r_op[2:0]}, r_a, r_b);
            repeat ($random % 64 + 64) @(posedge clk);  // the host pauses a little
        end
        wait_replies;
        check_replies;

        // 7. A burst: commands back to back while status frames come too, so
        //    the TX FIFO fills up. Nothing may be lost or sent twice.
        for (i = 0; i < 30; i = i + 1) begin
            r_op = $random % 8;
            r_a  = $random;
            r_b  = $random;
            command({5'd0, r_op[2:0]}, r_a, r_b);
        end
        wait_replies;
        check_replies;
        repeat (STATUS_PERIOD + 6 * BYTE_CYCLES) @(posedge clk);
        if (n_status - before < 3) begin
            $display("ERROR: only %0d status frames while status_en was 1", n_status - before);
            errors = errors + 1;
        end
        if (last_status_count !== n_results % 256) begin  // the latest status counts every result
            $display("ERROR: the last status frame counts %0d results, %0d were sent", last_status_count, n_results);
            errors = errors + 1;
        end
        status_en = 0;

        // 8. Afterwards: nothing extra arrives (no frame was sent twice).
        repeat (STATUS_PERIOD + 6 * BYTE_CYCLES) @(posedge clk);
        before = n_status;
        repeat (STATUS_PERIOD + 6 * BYTE_CYCLES) @(posedge clk);
        if (n_status != before) begin
            $display("ERROR: status frames keep coming after status_en went to 0");
            errors = errors + 1;
        end
        if (n_replies != n_expected) begin
            $display("ERROR: %0d replies arrived for %0d commands", n_replies, n_expected);
            errors = errors + 1;
        end

        if (errors == 0) $display("PASSED: %0d replies and %0d status frames checked", n_expected, n_status);
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
