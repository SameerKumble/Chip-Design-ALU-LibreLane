`timescale 1ns/1ps
module tb_timer;
    localparam DIV = 4;
    reg        clk = 0, rst = 1, start = 0;
    reg  [7:0] load = 0;
    wire [7:0] count;
    wire       busy, done;

    timer #(.W(8), .DIV(DIV)) uut (.clk(clk), .rst(rst), .start(start), .load(load),
                                   .count(count), .busy(busy), .done(done));

    always #5 clk = ~clk;

    integer errors = 0, k, cycles, pulses;
    reg [7:0] n;

    // Bus-functional task: start the timer with `value` and measure it.
    task run_timer (input [7:0] value);
        begin
            @(negedge clk) begin start = 1; load = value; end
            @(negedge clk) start = 0;      // the timer loaded on the edge before
            cycles = 0;
            pulses = 0;
            while (busy && cycles < 1000) begin
                @(negedge clk) cycles = cycles + 1;
                if (done) pulses = pulses + 1;
            end
            if (cycles != value * DIV || pulses != 1) begin
                errors = errors + 1;
                $display("ERROR load=%0d: took %0d cycles with %0d done pulses, expected %0d cycles and 1 pulse",
                         value, cycles, pulses, value * DIV);
            end
            @(negedge clk);
            if (done) begin
                errors = errors + 1;
                $display("ERROR load=%0d: done is still high after the pulse", value);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_timer.vcd");
        $dumpvars(0, tb_timer);
        repeat (2) @(negedge clk);
        rst = 0;
        run_timer(1);
        run_timer(3);
        for (k = 0; k < 6; k = k + 1) begin
            n = ($random & 8'h0F) + 1;     // 1..16
            run_timer(n);
        end
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
