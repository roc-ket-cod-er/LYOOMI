`default_nettype none

module top (
    input  wire clk_8mhz,   // 8 MHz clock driven by RP2040
    input  wire rst_n,      // Active-low reset from RP2040
    input  wire rc_delay,   // Rising-edge start trigger -> ui_in[0]
    output wire led_out     // WS2812B data stream -> uo_out[0]
);
    wire [7:0] uo_out;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    assign led_out = uo_out[0];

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