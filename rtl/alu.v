module alu #(
    parameter W = 8
) (
    input  wire [W-1:0] a,
    input  wire [W-1:0] b,
    input  wire [2:0]   op,
    output reg  [W-1:0] y,
    output reg          carry,
    output wire         zero,
    output wire         negative,
    output reg          overflow
);
    localparam OP_ADD = 3'd0, OP_SUB = 3'd1, OP_AND = 3'd2, OP_OR  = 3'd3,
               OP_XOR = 3'd4, OP_SHL = 3'd5, OP_SHR = 3'd6, OP_PASS = 3'd7;

    always @* begin 
        y        = {W{1'b0}};
        carry    = 1'b0;
        overflow = 1'b0;
        case (op)
            OP_ADD: begin
                {carry, y} = a + b;
                // TODO: signed overflow
                overflow = (a[W-1] == b[W-1]) && (y[W-1] != a[W-1]); // if a and b have the same sign but y's sign is always the opposite of a; 0 0 + 1 1 = [1 1, 0 = y]
            end
            // TODO: OP_SUB (carry = borrow), OP_AND, OP_OR, OP_XOR,
            OP_SUB: begin
                y = a - b;
                carry = a < b;
                overflow = (a[W-1] != b[W-1]) && (y[W-1] != a[W-1]); // a is less than b subtraction rule, if otherwise, a and b value are not the same 0 1 - 1 0 [1 0, 0 (1 minus zero equals 1) ]
            end
            OP_AND: begin
                y = a & b;
            end
            OP_OR: begin
                y = a | b;
            end
            OP_XOR: begin
                y = a ^ b;
            end
            //       OP_SHL and OP_SHR (the bit shifted out goes to carry)
            OP_SHL: begin
                {carry, y} = {a,1'b0};
            end
            OP_SHR: begin
                {y,carry} = {1'b0,a};
            end
            default: y = b;
        endcase
    end

    // TODO: zero and negative flags
    assign zero     = (y == {W{1'b0}});
    assign negative = y[W-1];
endmodule
