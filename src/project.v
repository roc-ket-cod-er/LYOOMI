
/*
 * Copyright (c) 2026 Madhav Garg
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_GOL (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);
    // Enable all IOs as outputs
    assign uio_oe = 8'hFF;

    // List all unused inputs to prevent warnings
    wire _unused = &{ena, ui_in[7:1], uio_in, 1'b0};

    assign uo_out[7:1] = 0;
    assign uio_out[7:0] = 0;

    wire rc_delay;
    reg led_drive;

    assign rc_delay = ui_in[0];
    assign uo_out[0] = led_drive;

	/* Make registers */
	reg [15:0] captured_seed;	// make a register to hold the random number generator's output (at a selected point of time, then held)
	reg [15:0] rng;				// make a register as the random number generator at any point of time
	reg [05:0] cell_index;		// make a register to hold the cell that we are modifying's index
    reg [11:0] counter;         // 12 bit (4096 state) counter!
	reg [2:0] state;			// Allow there to be many states


	reg [2:0] check;			// Check around the target cell, one cylce at a time.
    reg [3:0] neighbor_count;   // Register to hold the amount of neighbors.
	reg last_rc;				// hold the last rc state

    // The neighbor map looks like this:
    /* 0 1 2 */
    /* 3 X 4 */
    /* 5 6 7 */

    localparam SRST    = 3'b000;
    localparam SINIT   = 3'b001;
    localparam SRUN    = 3'b010;
    localparam SCOPY   = 3'b011;
    localparam SCHECK  = 3'b100;
    localparam SDECIDE = 3'b101;
	localparam SWRITE   = 3'b110;
    localparam SWAIT   = 3'b111;

    // Game map thingy
    reg /*[3:0]*/ game_map [63:0];
    reg /*[3:0]*/ modi_map [63:0];

    // Calculate the index of a neighbor, wrapping X and Y independently
    function [5:0] neighbor_index;
        input [5:0] center;
        input [2:0] n;

        reg [2:0] x;
        reg [2:0] y;
        reg [2:0] nx;
        reg [2:0] ny;

        begin
            x = center[2:0];		// Its really cool because these bits are effectively x8, so we'll do that later
            y = center[5:3];		// But the Y (right) bits are just normal!

            nx = x;
            ny = y;

            case (n)
                3'd0: begin nx = x - 3'd1; ny = y - 3'd1; end
                3'd1: begin nx = x;        ny = y - 3'd1; end
                3'd2: begin nx = x + 3'd1; ny = y - 3'd1; end
                3'd3: begin nx = x - 3'd1; ny = y;        end
                3'd4: begin nx = x + 3'd1; ny = y;        end
                3'd5: begin nx = x - 3'd1; ny = y + 3'd1; end
                3'd6: begin nx = x;        ny = y + 3'd1; end
                3'd7: begin nx = x + 3'd1; ny = y + 3'd1; end
            endcase

            neighbor_index = {ny, nx};
        end
    endfunction

    function [5:0] write_bit;
        /* Returns 1 if finished otherwise 0 (at index [5]) followed by the output drive and the value of the counter */
        input bit_to_write;
        input [3:0] counter;

        // Assuming clock speed of 8 MHz
        localparam hi0  = 4'd2;
        localparam low0 = 4'd10;

        localparam hi1  = 4'd7;
        localparam low1 = 4'd10;

        if (bit_to_write) begin
            if (counter <= hi1) begin
                write_bit = {1'b0, 1'b1, counter + 4'd1};
            end else begin
                if (counter >= low1)
                    write_bit = {1'b1, 1'b0, 4'd0};
                else
                    write_bit = {1'b0, 1'b0, counter + 4'd1};
            end
        end else begin
            if (counter <= hi0) begin
                write_bit = {1'b0, 1'b1, counter + 4'd1};
            end else begin
                if (counter >= low0)
                    write_bit = {1'b1, 1'b0, 4'd0};
                else
                    write_bit = {1'b0, 1'b0, counter + 4'd1};
            end
        end
        
    endfunction

    wire [5:0] write_result;
    assign write_result = write_bit(game_map[cell_index], counter[3:0]);

    /* Main Clock Loop */
    always @(posedge clk) begin
        last_rc <= rc_delay;

        /* Update the RNG */
        rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};

        /* Reset */
        if (!rst_n) begin
            rng <= 16'h0A0A;
            captured_seed <= 16'h0A0A;
            
            counter <= 0;
            state <= SRST;
            check <= 3'd0;
            led_drive <= 0;
            last_rc <= 1'b0;
            cell_index <= 0;
            neighbor_count <= 4'd0;
        end
        /* Capture variability in reset duration */
        else if (!last_rc && rc_delay) begin
            captured_seed <= rng;
            state <= SINIT;
            cell_index <= 6'd0;
        end
        /* yk if not reseting then run the other stuff */
        else begin
            if (state == SINIT) begin
                game_map[cell_index] <= /*rng[3:0]*/ rng[2:0] < 3'd3;

                if (cell_index == 63) begin
                    cell_index <= 0;
                    state <= SRUN;          // Once its done initializing, then run
                end else begin
                    cell_index <= cell_index + 1;
                end

            end else if (state == SRUN) begin
                // Reset variables then proceed to check neighbors
                check <= 3'd0;
                neighbor_count <= 4'd0;
                state <= SCHECK;

            end else if (state == SCHECK) begin
                // Check if the neighbor is alive
                if (game_map[neighbor_index(cell_index, check)])
                    neighbor_count <= neighbor_count + 4'd1;        // If so, add one to the alive neighbor count

                // If all neighbors checked, decide if this cell should stay alive
                if (check == 3'd7) begin
                    state <= SDECIDE;
                end else begin
                    check <= check + 3'd1;
                end

            end else if (state == SDECIDE) begin
                if (game_map[cell_index]) begin     // If it is alive
                    modi_map[cell_index] <= (neighbor_count == 4'd2) || (neighbor_count == 4'd3);   // Only stay alive if there are 2 or 3 neighbors, otherwise die
                end else begin                      // If its dead
                    modi_map[cell_index] <= (neighbor_count == 4'd3);                               // Revive if there are three neighbors
                end

                // Repeat for all 64 cells, and once done proceed to copy the modified map to the actual game map
                if (cell_index == 63) begin
                    cell_index <= 0;
                    state <= SCOPY;
                end else begin
                    cell_index <= cell_index + 1;
                    state <= SRUN;
                end

            end else if (state == SCOPY) begin
                // Copy the modified map to the game map.
                game_map[cell_index] <= modi_map[cell_index];
                
                // write the new game_map pixel
                counter <= 12'h000;
                state <= SWRITE;

            end else if (state == SWRITE) begin
                // Note that the LEDs use GRB.
                // Note that the counter is formatted like this:
                // [11]   -> Unused
                // [10:6] -> LED data bit index
                // [5]	  -> Is write complete?
                // [4]	  -> LED output
                // [3:0]  -> Timing counter

                counter[3:0] <= write_result[3:0];
                led_drive <= write_result[4];

                if (write_result[5]) begin
                    if (counter[10:6] == 5'd23) begin
                        if (cell_index == 63) begin
                            // Once done with all 63 cells, repeat, resetting variables and starting the next frame.
                            cell_index <= 0;
                            counter <= 12'h000;
                            state <= SWAIT;
                        end else begin
                            cell_index <= cell_index + 1'b1;
                            state <= SCOPY;
                        end
                    end else begin
                        counter[10:6] <= counter[10:6] + 1'b1;
                    end
                end
            end else if (state == SWAIT) begin
                led_drive <= 1'b0;
                counter <= counter + 12'h001;

                if (counter >= 2500) begin
                    state <= SRUN;
                end
            end
        end
    end
endmodule
