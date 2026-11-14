/* Based off of or AI code. */

module tb;

    reg clk = 0;
    reg st  = 0;
    wire [2:0] result;

    xor_example dut (
        .st(st),
        .clk(clk),
        .result(result)
    );

    always #2 clk = ~clk;

    initial begin
        $dumpfile("ai_wave.vcd");
        $dumpvars(0, tb);

        st = 1;
        #5;

        st = 0;
        #16;

        $finish;
    end

endmodule