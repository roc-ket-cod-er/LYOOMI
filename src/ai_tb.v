/* Based off of or AI code. */

module tb;

    reg clk = 0;
    reg st  = 0;
    wire result;

    xor_example dut (
        .st(st),
        .clk(clk),
        .result(result)
    );

    initial begin
        $dumpfile("ai_wave.vcd");
        $dumpvars(0, tb);

        always #2 clk = ~clk;

        st = 1;
        #5;

        st = 0;
        #5;

        $finish;
    end

endmodule