
module tb;
    reg clk = 0;
    reg rst_n = 0;

    wire [7:0] result;
    
    tt_um_example dut(
        .ui_in(8'b0),
        .uio_in(8'b0),
        .uio_out(),
        .uio_oe(),
        .ena(1'b1),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(result)
    );

    always #2 clk = ~clk;
    
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb);

        rst_n = 0;
        #5;

        rst_n = 1;
        #240;

        $finish;
    end

endmodule