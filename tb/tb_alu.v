`timescale 1ns/1ps
module tb_alu;
    reg  [7:0] a = 0, b = 0;
    reg  [2:0] op = 0;
    wire [7:0] y;
    wire       carry, zero, negative, overflow;

    alu #(.W(8)) uut (.a(a), .b(b), .op(op), .y(y), .carry(carry),
                      .zero(zero), .negative(negative), .overflow(overflow));

    // Reference model: the spec written as plainly as possible,
    // with integers instead of bit tricks.
    reg  [7:0] exp_y;
    reg        exp_c, exp_v;
    integer    s, errors = 0, checks = 0, i;

    task model;
        begin
            exp_c = 0;
            exp_v = 0;
            case (op)
                0: begin
                    exp_y = a + b;
                    exp_c = (a + b > 255);
                    s     = $signed(a) + $signed(b);
                    exp_v = (s > 127) || (s < -128);
                end
                1: begin
                    exp_y = a - b;
                    exp_c = (a < b);
                    s     = $signed(a) - $signed(b);
                    exp_v = (s > 127) || (s < -128);
                end
                2: exp_y = a & b;
                3: exp_y = a | b;
                4: exp_y = a ^ b;
                5: begin exp_y = a << 1; exp_c = a[7]; end
                6: begin exp_y = a >> 1; exp_c = a[0]; end
                default: exp_y = b;
            endcase
        end
    endtask

    // Apply one vector, wait for the logic to settle, compare everything.
    task check (input [2:0] o, input [7:0] x, input [7:0] z);
        begin
            op = o; a = x; b = z;
            #1;
            model;
            checks = checks + 1;
            if ({y, carry, zero, negative, overflow} !== {exp_y, exp_c, exp_y == 8'd0, exp_y[7], exp_v}) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("ERROR op=%0d a=%h b=%h: y=%h c=%b z=%b n=%b v=%b, expected y=%h c=%b v=%b",
                             op, a, b, y, carry, zero, negative, overflow, exp_y, exp_c, exp_v);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_alu.vcd");
        $dumpvars(0, tb_alu);
        // Directed corners first: carries, borrows, both overflow directions.
        check(0, 8'hFF, 8'h01);
        check(0, 8'h64, 8'h64);
        check(1, 8'h80, 8'h01);
        check(1, 8'h03, 8'h05);
        check(1, 8'h07, 8'h07);
        check(5, 8'h81, 8'h00);
        check(6, 8'h81, 8'h00);
        // Then random vectors for everything nobody thought of.
        for (i = 0; i < 200; i = i + 1)
            check($random, $random, $random);
        if (errors == 0) $display("PASSED: %0d vectors", checks);
        else             $display("FAILED: %0d of %0d vectors", errors, checks);
        $finish;
    end
endmodule
