/* tb.v */

/* run using `iverilog -o simulation.vvp project.v tb.v ; vvp simulation.vvp ; gtkwave wave.vcd` */

module tb;
    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] ui_in = 0;
    reg [7:0] uio_in = 0;

    wire [15:0] result;
    wire [7:0] upper_result;
    wire [7:0] lower_result;
    wire [7:0] oe;

    reg rc_delay = 0;

    assign ui_in[0] = rc_delay;

    tt_um_example dut(
        .ui_in(ui_in),
        .uio_in(uio_in),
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

        /* Reset */
        rst_n = 0;
        rc_delay = 0;

        #6;

        /* Begin */
        rst_n = 1;

        #6;
        rc_delay = 1;

        #2000;

        $finish;
    end
endmodule