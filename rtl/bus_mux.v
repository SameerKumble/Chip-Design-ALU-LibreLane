module bus_mux #(
    parameter W = 8
) (
    input  wire [3:0]     gnt,        // one-hot grant from the arbiter
    input  wire [4*W-1:0] m_data,     // master i drives m_data[i*W +: W]
    output reg  [W-1:0]   bus,
    output reg            bus_valid
);
    always @(*) begin // the bus automatically wakes up when any input changes
        case (gnt)
            4'b0001: begin bus = m_data[0*W +: W]; bus_valid = 1'b1; end
            4'b0010: begin bus = m_data[1*W +: W]; bus_valid = 1'b1; end
            4'b0100: begin bus = m_data[2*W +: W]; bus_valid = 1'b1; end
            4'b1000: begin bus = m_data[3*W +: W]; bus_valid = 1'b1; end
            default: begin bus = {W{1'b0}}; bus_valid = 1'b0; end
        endcase
    end
endmodule
