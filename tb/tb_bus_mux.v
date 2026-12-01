`timescale 1ns/1ps
module tb_bus_mux;
    reg  [3:0]  gnt = 0;
    reg  [31:0] m_data = 0;
    wire [7:0]  bus;
    wire        bus_valid;

    bus_mux #(.W(8)) uut (.gnt(gnt), .m_data(m_data), .bus(bus), .bus_valid(bus_valid));

    integer errors = 0, k, i;
    reg [7:0] exp_bus;
    reg       exp_valid;

    task check;
        begin
            #1;
            exp_bus   = 0;
            exp_valid = 0;
            for (i = 0; i < 4; i = i + 1)
                if (gnt == (4'b0001 << i)) begin
                    exp_bus   = m_data[i*8 +: 8];
                    exp_valid = 1;
                end
            if (bus !== exp_bus || bus_valid !== exp_valid) begin
                errors = errors + 1;
                if (errors <= 5) $display("ERROR gnt=%b m_data=%h: bus=%h valid=%b, expected %h %b",
                                          gnt, m_data, bus, bus_valid, exp_bus, exp_valid);
            end
        end
    endtask

    initial begin
        $dumpfile("build/tb_bus_mux.vcd");
        $dumpvars(0, tb_bus_mux);
        check;                                  // no grant at all
        for (k = 0; k < 40; k = k + 1) begin
            if (k % 3 == 0) gnt = 4'b0001 << ($random & 3);
            if (k % 7 == 0) gnt = 4'b0000;
            m_data = $random;                   // masters change their data every step
            check;
        end
        if (errors == 0) $display("PASSED");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule
