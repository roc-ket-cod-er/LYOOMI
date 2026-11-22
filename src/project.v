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
	// Aliases
	wire button_pressed = ui_in[0];

	// Enable all IOs as outputs
	assign uio_oe = 8'hFF;

	// List all unused inputs to prevent warnings
	wire _unused = &{ena, ui_in[7:1], uio_in, 1'b0};

	/* Make registers */
	reg last_button_state;
	reg [15:0] captured_seed;	// make a register to hold the random number generator's output (at a selected point of time, then held)
	reg [15:0] rng;				// make a register as the random number generator at any point of time
	reg [05:0] cell_index;		// make a register to hold the cell that we are modifying's index
	reg [01:0] state;			// Allow there to be multiple states

	// 00 -> CLEAR, 01 -> INIT, 10 -> smth, 11 -> RUN
	localparam CLEAR = 2'b00;
	localparam INITIALIZE = 2'b01;
	localparam RUN = 2'b10;

	// Game map thingy
	reg [3:0] game_map [63:0];

	// Initial entropy
	reg [2:0] nots;

	wire nots[1] = ~nots[0];
	wire nots[2] = ~nots[1];
	wire nots[0] = ~nots[2];

	/* Main Clock Loop */
	always @(posedge clk) begin
		/* Something to note is that this reset is *syncronous*, meaning that it will only activate in accordance with the clock */
		if (!rst_n) begin    // If the rst_n pin is low, then you want to set the rng equal to something of your choice, (this is pretty much the seed) and
			rng <= 16'h0A0A;   // in this case its just whatever thingymagig I chose, 0A0A.
			last_button_state <= 1'b0;
			captured_seed <= 16'h0A0A;
			state <= CLEAR;
		end
		else begin
			/* Update the last button state */
			last_button_state <= button_pressed;  	// Because this is non blocking, it should be first (still all `<=` commands run at the same time!)
													// so it will be overwritten if the botton is succesfully triggered

			/* Captures a seed of the RNG to use for simulation */
			if (button_pressed && !last_button_state) begin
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
