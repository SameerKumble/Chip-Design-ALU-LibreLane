module rr_arbiter #(
    parameter N = 4
) (
    input  wire         clk,
    input  wire         rst,          // synchronous, active high
    input  wire [N-1:0] req,
    output reg  [N-1:0] gnt           // one-hot grant for one cycle, or 0
);
    localparam IW = (N > 1) ? $clog2(N) : 1;

    reg [IW-1:0] last;                // index of the most recent grant

    // The next winner, found by the search below.
    reg [N-1:0]  pick;                // one-hot, or 0 when nobody requests
    reg [IW-1:0] pick_idx;            // index of the winner
    reg          found;
    integer      i, k;

    always @* begin
        pick     = {N{1'b0}};
        pick_idx = last;
        found    = 1'b0;
        // TODO: check the masters in round-robin order, starting just after
        for(i=1;i<=N;i=i+1) begin
            k = (last+i)%N;
            if(!found && req[k]) begin
                pick[k] = 1'b1;
                pick_idx = k[IW-1:0];
                found = 1'b1;
            end
        end
        //       `last` and wrapping around; the first requester wins.
    end

    always @(posedge clk) begin   // on clocked block, otherwise every reset edge will reset the grant and last
        if (rst) begin
            gnt  <= {N{1'b0}};
            last <= N - 1;            // so requester 0 is first in line after reset
        end else begin
            // TODO: register the grant and remember the winner in `last`.
            gnt <= pick;
            if(found)
                last <= pick_idx;
        end
    end
endmodule
