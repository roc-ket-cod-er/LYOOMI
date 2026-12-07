`default_nettype none

module top (
    input  wire       clk_8mhz,
    input  wire       rst_n,
    input  wire       rc_delay,
    output wire       led_out,
    output wire [2:0] led
);

    wire [7:0] ui_in;
    wire [7:0] uo_out;
    wire [7:0] uio_in;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    assign ui_in[0]   = rc_delay; // Start trigger
    assign ui_in[1]   = 1'b1;     // Play = HIGH (1 = play, 0 = pause)
    assign ui_in[3:2] = 2'b00;    // Brightness (00 = brightest, 11 = dimmest)

    assign ui_in[5:4] = 2'b11;    // Speed (11 = fastest [150ms], 00 = slowest)
    assign ui_in[7:6] = 2'b00;    // Left/Right neighbor inputs (tied low for 1 board)
    assign uio_in[2:1] = 2'b00;      // Up/Down neighbor inputs (tied low)
    
    assign uio_in[0]   = ~uio_oe[0]; 
    assign uio_in[3]   = ~uio_oe[4]; // Loop back reseed (~uio_oe[4]) to reset_now (uio_in[3])
    assign uio_in[7:4] = 4'b0000;


    assign led_out = uo_out[0];
    
    assign led[0] = uo_out[0];
    assign led[1] = ~uio_oe[0];
    
    tt_um_GOL game_of_life (
        .ui_in   (ui_in),
        .uo_out  (uo_out),
        .uio_in  (uio_in),
        .uio_out (uio_out),
        .uio_oe  (uio_oe),
        .ena     (1'b1),
        .clk     (clk_8mhz),
        .rst_n   (rst_n)
    );

endmodule