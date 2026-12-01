`timescale 1ns/1ps
module tb_fifo;
    reg        clk = 0, rst = 1, push = 0, pop = 0;
    reg  [7:0] din = 0;
    wire [7:0] dout;
    wire       full, empty;
    wire [3:0] level;

    fifo #(.W(8), .AW(3)) uut (.clk(clk), .rst(rst), .push(push), .din(din), .pop(pop),
                               .dout(dout), .full(full), .empty(empty), .level(level));

    always #5 clk = ~clk;

    // Scoreboard: a model of the FIFO as a plain array with head and count.
    reg [7:0] model [0:7];
    integer   head = 0, count = 0, errors = 0, pushes = 0, pops = 0, k;
    reg       took_push, took_pop;

    // One clock cycle of bus activity: drive push/pop, compare, then update the model.
    task cycle (input do_push, input [7:0] data, input do_pop);
        begin
            @(negedge clk) begin push = do_push; din = data; pop = do_pop; end
            if (do_pop && count > 0 && dout !== model[head]) begin
                errors = errors + 1;
                if (errors <= 5) $display("ERROR: popped %h, expected %h", dout, model[head]);
            end
            @(posedge clk) #1;
            took_pop  = do_pop && count > 0;      // decided on the state before the edge
            took_push = do_push && count < 8;
            if (took_pop) begin
                head  = (head + 1) % 8;
                count = count - 1;
                pops  = pops + 1;
            end
            if (took_push) begin
                model[(head + count) % 8] = data;
                count  = count + 1;
                pushes = pushes + 1;
            end
            if (level !== count || full !== (count == 8) || empty !== (count == 0)) begin
                errors = errors + 1;
                if (errors <= 5) $display("ERROR: level=%0d full=%b empty=%b, expected level=%0d", level, full, empty, count);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_fifo.vcd");
        $dumpvars(0, tb_fifo);
        repeat (2) @(negedge clk);
        rst = 0;
        // Directed: fill past full, then drain past empty.
        for (k = 0; k < 10; k = k + 1) cycle(1, 8'hA0 + k, 0);
        for (k = 0; k < 10; k = k + 1) cycle(0, 8'h00, 1);
        // Random traffic, biased so the FIFO visits both ends.
        for (k = 0; k < 300; k = k + 1) cycle(($random & 3) != 0, $random, ($random & 3) == 0 || k > 200);
        @(negedge clk) begin push = 0; pop = 0; end
        if (errors == 0) $display("PASSED: %0d pushes, %0d pops", pushes, pops);
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
