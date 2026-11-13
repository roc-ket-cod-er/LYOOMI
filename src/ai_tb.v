// Based off of or AI code.

module tb;

    reg a, b;
    wire result;

    xor_example dut (
        .a(a),
        .b(b),
        .result(result)
    );

    initial begin
        $dumpfile("ai_wave.vcd");
        $dumpvars(0, tb);
        
        a = 0; b = 0;
        #10;

        a = 0; b = 1;
        #10;

        a = 1; b = 0;
        #10;

        a = 1; b = 1;
        #10;

        $finish;
    end

endmodule