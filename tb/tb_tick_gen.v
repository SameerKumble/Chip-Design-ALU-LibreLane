`timescale 1ns/1ps
module tb_tick_gen;
    reg        clk = 0, rst = 1, en = 0;
    reg  [7:0] period = 1;
    wire       tick;

    tick_gen #(.W(8)) uut (.clk(clk), .rst(rst), .en(en), .period(period), .tick(tick));

    always #5 clk = ~clk;

    integer errors = 0, k, ticks, gap, last;

    // Run for `cycles` clocks and check that ticks come exactly `p` cycles apart.
    task measure (input [7:0] p, input integer cycles);
        integer c;
        begin
            @(negedge clk) begin period = p; en = 1; end
            ticks = 0;
            last  = 0;
            for (c = 1; c <= cycles; c = c + 1) begin
                @(negedge clk);
                if (tick) begin
                    gap = c - last;
                    if (gap != p) begin
                        errors = errors + 1;
                        $display("ERROR period=%0d: tick after %0d cycles", p, gap);
                    end
                    last  = c;
                    ticks = ticks + 1;
                end
            end
            if (ticks != cycles / p) begin
                errors = errors + 1;
                $display("ERROR period=%0d: %0d ticks in %0d cycles, expected %0d", p, ticks, cycles, cycles / p);
            end
            @(negedge clk) en = 0;
            @(negedge clk);
        end
    endtask

    initial begin
        $dumpfile("build/tb_tick_gen.vcd");
        $dumpvars(0, tb_tick_gen);
        repeat (2) @(negedge clk);
        rst = 0;
        measure(1, 8);
        measure(3, 12);
        for (k = 0; k < 4; k = k + 1)
            measure(($random & 8'h07) + 2, 40);
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
