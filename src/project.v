/*
 * Copyright (c) 2026 Madhav Garg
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

	assign uio_oe = 8'hFF;

	// List all unused inputs to prevent warnings
	wire _unused = &{ena, ui_in[7:1], uio_in, 1'b0};

	reg last_button_state;
	reg [15:0] captured_seed;
	// make a register to hold the random number generator
	reg [15:0] rng;     // The `h` here is basically for hexadecimal which is kinda like binary but holds a lot more states in each character
						// Its much more convenient then writing it in binary. Hex basically combines 4 bits into one character

	// Every time that the clock (clk) has a positive edge, then do the following code!
	always @(posedge clk) begin
		/* Something to note is that this reset is *syncronous*, meaning that it will only activate in accordance with the clock */
		if (!rst_n) begin    // If the rst_n pin is low, then you want to set the rng equal to something of your choice, (this is pretty much the seed) and
			rng <= 16'h0A0A;   // in this case its just whatever thingymagig I chose, 0A0A.
			last_button_state <= 1'b0;
			captured_seed <= 16'h0A0A;
		end
		else begin
			/* Update the last button state */
			last_button_state <= ui_in[0];   	// Because this is non blocking, it should run first
												// so it will be overwritten if the botton is succesfully triggered

			/* Captures a seed of the RNG to use for simulation */
			if (ui_in[0] && !last_button_state) begin
				captured_seed <= rng;
			end

			/* Update the RNG */
			rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};		// Basically, and XOR is just telling you whether the number of '1's is odd.
																			// Then, it deltes the 15th bit and instead adds the new one, made by XORing bits 16, 14, 13, and 11.
		end
	end

	assign uo_out  = rng[7:0];
	assign uio_out = rng[15:8];

endmodule
