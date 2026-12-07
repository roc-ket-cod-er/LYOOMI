`default_nettype none

module top (
    input  wire       clk_8mhz, // Mapped to T2 (8 MHz clock)
    input  wire       rst_n,    // Mapped to R2 (Active-low reset)
    input  wire       rc_delay, // Mapped to R1 (Rising edge triggers start)
    output wire       led_out,  // Mapped to R3 (WS2812B LED data out)
    output wire [2:0] led       // Mapped to E13, D14, E12 (Status LEDs)
);

    wire [7:0] ui_in;
    wire [7:0] uo_out;
    wire [7:0] uio_in;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    // 1. Dedicated Inputs
    assign ui_in[0]   = rc_delay; // Start trigger
    assign ui_in[1]   = 1'b1;     // Play = HIGH (1 = play, 0 = pause)
    assign ui_in[3:2] = 2'b00;    // Brightness (00 = brightest)
    assign ui_in[5:4] = 2'b00;    // Speed (11 = fastest [150ms])
    assign ui_in[7:6] = 2'b00;    // Left/Right neighbor inputs

    // 2. Bidirectional Handshake (single board)
    assign uio_in[0]   = ~uio_oe[0]; // Loop back ready (~uio_oe[0]) to is_ready
    assign uio_in[2:1] = 2'b00;      // Up/Down neighbor inputs
    assign uio_in[3]   = ~uio_oe[3];       // Keep reset_now low (prevents sticky reseed lockup)
    assign uio_in[7:4] = 4'b0000;

    // 3. Outputs & Status LEDs
    assign led_out = uo_out[0];
    assign led[0]  = uo_out[0];   // Flickers when WS2812B data transmits
    assign led[1]  = ~uio_oe[3];  // Reseed status
    assign led[2]  = rst_n;       // Reset state (ON when running)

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