`timescale 1ns/1ps
module tb_uart_tx;
    localparam CPB = 4;
    reg        clk = 0, rst = 1, start = 0;
    reg  [7:0] data = 0;
    wire       tx, busy;

    uart_tx #(.CLKS_PER_BIT(CPB)) uut (.clk(clk), .rst(rst), .start(start), .data(data), .tx(tx), .busy(busy));

    always #5 clk = ~clk;

    integer errors = 0, k, received = 0;
    reg [7:0] got, sent;

    // Transmit side of the bus: hand one byte to the design.
    task send (input [7:0] value);
        begin
            @(negedge clk) begin start = 1; data = value; end
            @(negedge clk) start = 0;
        end
    endtask

    // Receive side: a model receiver that samples the line in the middle of each bit.
    task receive (output [7:0] value);
        integer b;
        begin
            @(negedge tx);                          // start bit begins
            repeat (CPB / 2) @(posedge clk);        // to the middle of the start bit
            if (tx !== 1'b0) begin errors = errors + 1; $display("ERROR: start bit too short"); end
            for (b = 0; b < 8; b = b + 1) begin
                repeat (CPB) @(posedge clk);
                value[b] = tx;
            end
            repeat (CPB) @(posedge clk);
            if (tx !== 1'b1) begin errors = errors + 1; $display("ERROR: missing stop bit"); end
        end
    endtask

    // The model receiver runs as its own process, next to the stimulus.
    always begin
        receive(got);
        received = received + 1;
    end

    // Watchdog: a transmitter that never finishes a frame must not hang the testbench.
    initial begin
        #20000;
        $display("ERROR: timeout, the transmitter got stuck");
        $finish;
    end

    initial begin
        $dumpfile("build/tb_uart_tx.vcd");
        $dumpvars(0, tb_uart_tx);
        repeat (2) @(negedge clk);
        rst = 0;
        if (tx !== 1'b1 || busy !== 1'b0) begin errors = errors + 1; $display("ERROR: line not idle after reset"); end
        for (k = 0; k < 6; k = k + 1) begin
            sent = (k == 0) ? 8'h4D : $random;
            send(sent);
            wait (received == k + 1);
            if (got !== sent) begin
                errors = errors + 1;
                $display("ERROR: sent %h, the line carried %h", sent, got);
            end
            wait (!busy);
        end
        if (errors == 0) $display("PASSED: 6 frames");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
