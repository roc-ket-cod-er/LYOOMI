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
  wire _unused = &{ena, 1'b0};

  // make a register to hold the random number generator
  reg [15:0] rng;    // The `h` here is basically for hexadecimal which is kinda like binary but holds a lot more states in each character
                      // Its much more convenient then writing it in binary. Hex basically combines 4 bits into one character

  // Every time that the clock (clk) has a positive edge, then do the following code!
  // Basically, and XOR is just telling you whether the number of '1's is odd. Apprently its used in some types of random number generators
  // Then, it deltes the 15th bit and instead adds the new some
  always @(posedge clk) begin
    if (!rst_n) begin   // If the rst pin is low, then you want to set the rng equal to something random (as in of your choice, this is pretty much the seed)
      rng <= 16'h0A0A;   // in this case its just whatever thingymagig I chose, 0A0A.
    end
    else begin
      rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};  // Apparently you can't update two things in one clock cycle ... how annoying.
    end
  end

endmodule
