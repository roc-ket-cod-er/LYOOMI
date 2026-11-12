/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_example (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // All output pins must be assigned. If not used, assign to 0.
  assign uo_out  = ui_in + uio_in;  // Example: ou_out is the sum of ui_in and uio_in
  assign uio_out = 0;
  assign uio_oe  = 0;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, clk, rst_n, 1'b0};

  // I'm declaring a counter so that you can reuse it. Right now its being used to make the seed of the Random Number Generator (RNG)
  reg [9:0] counter;
  // Set the counter to zero to start with, but it doesn't really matter as it will just keep changing until the user starts.
  // idk i'm thinking that I'll add some way of having maybe a capacitor so that you don't have to press a clunky button to start the simulation
  counter <= 10'b0000000000

  // Apparently this counts upwards! Fun!
  // I have no clue what `always` does, but basically when the clk has a 'posedge' it will add one to the counter.
  always @(posedge clk) begin
    counter <= counter + 1'b1
  end

endmodule
