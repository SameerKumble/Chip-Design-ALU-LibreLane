module fifo #(                        // helps absorb bursts
    parameter W  = 8,
    parameter AW = 3                  // DEPTH = 2**AW entries
) (
    input  wire         clk,
    input  wire         rst,          // synchronous, active high
    input  wire         push,
    input  wire [W-1:0] din,
    input  wire         pop,
    output wire [W-1:0] dout,         // the oldest entry (valid while !empty)
    output wire         full,
    output wire         empty,
    output reg  [AW:0]  level         // 0 .. DEPTH: one bit wider than a pointer
);
    localparam DEPTH = 1 << AW;

    reg [W-1:0]  mem [0:DEPTH-1];
    reg [AW-1:0] wr_ptr, rd_ptr;

    // TODO: ignore a push while full and a pop while empty
    wire do_push = push && !full;
    wire do_pop  = pop && !empty;

    assign full  = (level == DEPTH);              
    assign empty = (level == 0);    
    assign dout  = mem[rd_ptr];

    always @(posedge clk) begin
        if (rst) begin
            wr_ptr <= {AW{1'b0}};
            rd_ptr <= {AW{1'b0}};
            level  <= {(AW+1){1'b0}};
        end else begin
            // TODO: write din at wr_ptr on a push, advance rd_ptr on a pop,
            if(do_push) begin
            mem[wr_ptr] <= din;
            wr_ptr <= wr_ptr + 1'b1;
            end
            if(do_pop) begin
                rd_ptr <= rd_ptr + 1'b1;
            //       and keep level equal to the number of stored entries
            end
            case({do_push,do_pop})
                2'b10: level <= level +1'b1;
                2'b01: level <= level - 1'b1;
                default: level <= level;                            
            endcase
        end
    end
endmodule
