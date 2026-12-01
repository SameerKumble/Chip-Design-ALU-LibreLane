`timescale 1ns/1ps
module tb_rr_arbiter;
    reg        clk = 0, rst = 1;
    reg  [3:0] req = 0;
    wire [3:0] gnt;

    rr_arbiter #(.N(4)) uut (.clk(clk), .rst(rst), .req(req), .gnt(gnt));

    always #5 clk = ~clk;

    // Reference model of the round-robin rule, kept as an index.
    integer last = 3, errors = 0, k, i, idx, wins0, wins3;
    reg [3:0] expected = 4'b0000;

    // One clock cycle: check the grant for the previous request (it is registered),
    // then present the next request and predict its grant.
    task cycle (input [3:0] r);
        begin
            @(negedge clk);
            if (gnt !== expected) begin
                errors = errors + 1;
                if (errors <= 5) $display("ERROR req=%b: gnt=%b, expected %b", req, gnt, expected);
            end
            if (gnt[0]) wins0 = wins0 + 1;
            if (gnt[3]) wins3 = wins3 + 1;
            req = r;
            expected = 4'b0000;
            idx = -1;
            for (i = 1; i <= 4; i = i + 1)
                if (idx < 0 && r[(last + i) % 4]) idx = (last + i) % 4;
            if (idx >= 0) begin
                expected[idx] = 1'b1;
                last = idx;
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_rr_arbiter.vcd");
        $dumpvars(0, tb_rr_arbiter);
        wins0 = 0;
        wins3 = 0;
        repeat (2) @(negedge clk);
        rst = 0;
        // Everybody asks: grants must rotate 0, 1, 2, 3, 0, ...
        for (k = 0; k < 8; k = k + 1) cycle(4'b1111);
        // Two masters that never let go must share the bus equally.
        for (k = 0; k < 10; k = k + 1) cycle(4'b1001);
        if (wins0 < 5 || wins3 < 5) begin
            errors = errors + 1;
            $display("ERROR: unfair, master 0 won %0d times and master 3 %0d times", wins0, wins3);
        end
        // Random traffic
        for (k = 0; k < 60; k = k + 1) cycle($random);
        cycle(4'b0000);
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
