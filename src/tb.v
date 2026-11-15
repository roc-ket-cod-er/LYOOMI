
module tb;
    reg clk = 0;
    reg rst = 0;

    wire [7:0] result;
    
    tt_um_example dut(
        .clk(clk)
        .rst_n(rst)
        .uo_out(result)
    );

    always #2 clk = ~clk;
    
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb);

        rst_n = 1;
        #5;

        rst_n = 0;
        #240;

        $finish
    end

endmodule