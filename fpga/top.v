`default_nettype none

module top (
    input  wire       clk_8mhz,
    input  wire       rst_n,
    input  wire       rc_delay,
    output wire       led_out,
    output wire [2:0] led
);
    wire [7:0] uo_out;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    assign led_out = uo_out[0];
    assign led[0]  = rst_n;
    assign led[1]  = rc_delay;
    assign led[2]  = uo_out[0];

    tt_um_GOL game_of_life (
        .ui_in  ({7'd0, rc_delay}),
        .uo_out (uo_out),
        .uio_in (8'd0),
        .uio_out(uio_out),
        .uio_oe (uio_oe),
        .ena    (1'b1),
        .clk    (clk_8mhz),
        .rst_n  (rst_n)
    );
endmodule