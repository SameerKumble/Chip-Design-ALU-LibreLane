module addsub #(
    parameter W = 8
) (
    input  wire [W-1:0] a,
    input  wire [W-1:0] b,
    input  wire         sub,
    output reg  [W-1:0] y,
    output reg          carry,
    output reg          overflow,
    output wire         zero
);
    always @* begin
        if (sub) begin
            y     = a - b;
            carry = (a < b);
            overflow = (a[W-1]!=b[W-1]) && (y[W-1]!=a[W-1]); // if a and b have opposite signs, y ,must keep a's sign
        end else begin
            {carry, y} = a + b; // initially carry = y ignored the carry, now there is one separate carry part with 2 y's output binary digit holders  
            overflow = (a[W-1] == b[W-1]) && (y[W-1] != a[W-1]); // if a and b have same signs, y must keep the same sign
        end
    end

    assign zero = (y == {W{1'b0}});
endmodule
