module timer #(                  // programmable one shot countdown timer that slows down the system clock using a pre scaler, counts down from load to 0
    parameter W   = 8,
    parameter DIV = 4            // clock cycles per count step
) (
    input  wire         clk,
    input  wire         rst,     // synchronous, active high
    input  wire         start,
    input  wire [W-1:0] load,
    output reg  [W-1:0] count,
    output wire         busy,
    output reg          done     // one-cycle pulse when count reaches 0
);
    localparam PW = (DIV > 1) ? $clog2(DIV) : 1;
    reg [PW-1:0] presc;

    assign busy = (count != 0);

    always @(posedge clk) begin   // default 0 on every clock cycle
        done <= 1'b0;
        if (rst) begin                     // on rst = 1, both count and presc clear to 0
            count <= {W{1'b0}};   
            presc <= {PW{1'b0}};
        end else if (start) begin          // on start = 1, count loads the target number from load and presc clears to 0
            count <= load;
            presc <= {PW{1'b0}};
        end else if (busy) begin            
            if (presc == DIV - 1) begin
                presc <= {PW{1'b0}};
                count <= count - 1'b1;
                if (count == 1)
                    done <= 1'b1;
            end else begin
                presc <= presc + 1'b1;      // presc wraps back to 0, count decreases by 1
        end
            end
            end
        // TODO: while busy, count presc from 0 to DIV-1; on DIV-1, wrap presc
        
        //       and decrement count. Pulse done when count goes from 1 to 0.
endmodule
