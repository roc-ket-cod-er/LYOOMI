
module tb;
    reg clk = 0;
    reg rst_n = 0;

    wire [15:0] result;
    wire [07:0] upper_result;
    wire [07:0] lower_result;
    wire [07:0] oe;
    
    tt_um_example dut(
        .ui_in(8'b0),
        .uio_in(8'b0),
        .uio_out(upper_result),
        .uio_oe(oe),
        .ena(1'b1),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(lower_result)
    );

    always #2 clk = ~clk;
    assign result = {upper_result, lower_result};
    
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb);

        rst_n = 0;
        #5;

        rst_n = 1;
        #4096;

        $finish;
    end

endmodule