`timescale 1ns/1ps
module tb_addsub;
    reg  [7:0] a = 0, b = 0;
    reg        sub = 0;
    wire [7:0] y;
    wire       carry, overflow, zero;

    addsub #(.W(8)) uut (.a(a), .b(b), .sub(sub), .y(y), .carry(carry), .overflow(overflow), .zero(zero));

    integer errors = 0, i;
    reg [8:0] wide;
    integer   s;

    // Compare against a model built from wider arithmetic.
    task check (input op, input [7:0] x, input [7:0] z);
        begin
            sub = op; a = x; b = z;
            #1;
            wide = op ? {1'b0, x} - {1'b0, z} : {1'b0, x} + {1'b0, z};
            s    = op ? $signed(x) - $signed(z) : $signed(x) + $signed(z);
            if ({carry, y} !== wide || overflow !== (s > 127 || s < -128) || zero !== (wide[7:0] == 0)) begin
                errors = errors + 1;
                if (errors <= 4)
                    $display("ERROR sub=%b a=%0d b=%0d: y=%0d c=%b v=%b, expected y=%0d c=%b v=%b",
                             op, x, z, y, carry, overflow, wide[7:0], wide[8], s > 127 || s < -128);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_addsub.vcd");
        $dumpvars(0, tb_addsub);
        check(0, 100, 50);    // no carry, but the MSB of the sum is 1
        check(1, 128, 1);     // signed overflow of a subtraction
        for (i = 0; i < 100; i = i + 1)
            check($random, $random, $random);
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
