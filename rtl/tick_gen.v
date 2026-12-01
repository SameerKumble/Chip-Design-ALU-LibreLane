module tick_gen #(                     // the module = synchronous timer circuit that outputs a single-cycle tick pulse every period clock cycles while enabled (en==1) and cleanly restarts from 0 and restarts from 0 whenever disabled
    parameter W = 8
) (
    input  wire         clk,
    input  wire         rst,
    input  wire         en,
    input  wire [W-1:0] period,   // cycles between ticks, at least 1
    output reg          tick      // one-cycle pulse every `period` cycles
);
    reg [W-1:0] cnt; // keep a count of the number of clock cycles

    always @(posedge clk) begin            // run only at the exact instant clk transitions from 0 to 1
        if (rst) begin                     // non-blocking to prevent race conditions
            cnt  <= {W{1'b0}};             // 1. when rst = 1 on a rising clock edge, cnt is wiped to all 0s, tick = 0s
            tick <= 1'b0;                  
        end else begin       // 2. reset/default pulse behaviour - if tick = 1, it automatically turns back to 0 on the next cycle
                tick <= 1'b0;
            if(en) begin 
                if(cnt>=period - 1'b1) begin // zero based counting 
                    cnt <= {W{1'b0}};
                    tick <= 1;
                end else begin
                cnt <= cnt + 1'b1;         
            end
            end else begin                   // restarting on disable
                cnt <= {W{1'b0}};
        end
        end
    end
endmodule
