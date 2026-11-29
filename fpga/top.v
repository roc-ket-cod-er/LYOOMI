`default_nettype none

module top ();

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