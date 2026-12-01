`timescale 1ns/1ps
module tb_uart_rx;
    localparam CPB = 4;
    reg        clk = 0, rst = 1, rx = 1;
    wire [7:0] data;
    wire       valid;

    uart_rx #(.CLKS_PER_BIT(CPB)) uut (.clk(clk), .rst(rst), .rx(rx), .data(data), .valid(valid));

    always #5 clk = ~clk;

    integer errors = 0, pulses = 0, k;
    reg [7:0] value;

    always @(posedge clk) if (valid) pulses = pulses + 1;

    // Bus-functional model of a sender: one 8N1 frame, `stop` is the stop-bit level.
    task send_frame (input [7:0] byte_in, input stop);
        integer b;
        begin
            @(negedge clk) rx = 0;
            repeat (CPB) @(negedge clk);
            for (b = 0; b < 8; b = b + 1) begin
                rx = byte_in[b];
                repeat (CPB) @(negedge clk);
            end
            rx = stop;
            repeat (CPB) @(negedge clk);
            rx = 1;
            repeat (2 * CPB) @(negedge clk);   // idle gap, lets the receiver finish
        end
    endtask

    task expect_byte (input [7:0] byte_in);
        begin
            pulses = 0;
            send_frame(byte_in, 1'b1);
            if (data !== byte_in || pulses != 1) begin
                errors = errors + 1;
                $display("ERROR: sent %h, received %h with %0d valid pulses", byte_in, data, pulses);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_uart_rx.vcd");
        $dumpvars(0, tb_uart_rx);
        repeat (3) @(negedge clk);
        rst = 0;
        repeat (2) @(negedge clk);
        expect_byte(8'h4D);
        for (k = 0; k < 5; k = k + 1) begin
            value = $random;
            expect_byte(value);
        end
        // A frame without a stop bit must be dropped.
        pulses = 0;
        send_frame(8'hA5, 1'b0);
        if (pulses != 0) begin
            errors = errors + 1;
            $display("ERROR: accepted a frame without a stop bit");
        end
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
