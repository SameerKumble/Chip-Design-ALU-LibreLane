`timescale 1ns/1ps                                  // verilog testbench that simulated fifo module, pushes 3 bytes, pops them out
module tb_fifo;
    reg        clk = 0, rst = 1, push = 0, pop = 0;
    reg  [7:0] din = 0;
    wire [7:0] dout;
    wire       full, empty;
    wire [3:0] level;

    fifo #(.W(8), .AW(3)) uut (.clk(clk), .rst(rst), .push(push), .din(din), .pop(pop),
                               .dout(dout), .full(full), .empty(empty), .level(level));

    always #5 clk = ~clk;

    integer errors = 0;
    integer i;

    task expect_level(input[3:0] n);
        begin
            #1;
            if(level!==n || full!==(n==8)|| empty!==(n==0)) begin
                errors = errors + 1;
                $display("ERROR: level=%0d full=%b empty=%b, expected n=%0d", level, full, empty, n);
            end
        end
    endtask

    task push_word (input [7:0] data);
        begin
            @(negedge clk) begin push = 1; din = data; end
            @(negedge clk) push = 0;
        end
    endtask

    // Pop one entry and compare it with what should come out.
    task pop_check (input [7:0] expected);
        begin
            @(negedge clk) pop = 1;
            if (dout != expected) begin
                errors = errors + 1;
                $display("ERROR: popped %h, expected %h", dout, expected);
            end
            @(negedge clk) pop = 0;
        end
    endtask

    initial begin
        $dumpfile("build/tb_fifo_scoreboard.vcd");
        $dumpvars(0, tb_fifo);
        repeat (2) @(negedge clk);
        rst = 0;
        expect_level(0);

        @(negedge clk) pop=1;
        @(negedge clk) pop=0;
        expect_level(0);

        for(i=0;i<8;i=i+1) begin
            push_word(8'h10+i[7:0]);
            expect_level(i[3:0]+4'd1);
        end
        push_word(8'hFF);
        expect_level(8);

        pop_check(8'h10);
        expect_level(7);
        @(negedge clk) begin push=1; pop=1; din=8'h44;end
        #1;
        if(dout!==8'h11) errors = errors+1;
        @(negedge clk) begin push=0; pop=0; end
        expect_level(7);

        for(i=2;i<8;i=i+1) pop_check(8'h10+i[7:0]);
        pop_check(8'h44);
        expect_level(0);
        @(negedge clk) pop=1;
        @(negedge clk) pop=0;
        expect_level(0);
        
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
