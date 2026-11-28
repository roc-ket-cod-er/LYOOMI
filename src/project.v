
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
    // Enable all IOs as outputs
    assign uio_oe = 8'hFF;

    // List all unused inputs to prevent warnings
    wire _unused = &{ena, ui_in[7:1], uio_in, 1'b0};

    wire rc_delay;
    assign rc_delay = ui_in[0];

	/* Make registers */
	reg [15:0] captured_seed;	// make a register to hold the random number generator's output (at a selected point of time, then held)
	reg [15:0] rng;				// make a register as the random number generator at any point of time
	reg [05:0] cell_index;		// make a register to hold the cell that we are modifying's index
	reg [2:0] state;			// Allow there to be many states

	reg [2:0] check;			// Check around the target cell, one cylce at a time.
	reg [3:0] neighbor;			// Hold the states of the neighbors.
    reg [3:0] neighbor_count;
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

    function /*[3:0]*/ game_map_at_location;
        input [2:0] x;
        input [2:0] y;

        begin
            game_map_at_location = game_map[x+y*8];
        end
    endfunction

    /* Main Clock Loop */
    always @(posedge clk) begin
        last_rc <= rc_delay;

        /* Update the RNG */
        rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};

        /* Reset */
        if (!rst_n) begin
            rng <= 16'h0A0A;
            captured_seed <= 16'h0A0A;
            last_rc <= 1'b0;
            state <= SRST;
            check <= 3'd0;
            neighbor <= 8'b0;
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
                game_map[cell_index] <= rng[/*3:*/0];

                if (cell_index == 63) begin
                    cell_index <= 0;
                    state <= SRUN;
                end else begin
                    cell_index <= cell_index + 1;
                end
            end else if (state == SRUN) begin
                check <= 3'd0;
                neighbor_count <= 4'd0;
                state <= SCHECK;

            end else if (state == SCHECK) begin
                if (game_map[neighbor_index(cell_index, check)])
                    neighbor_count <= neighbor_count + 4'd1;

                if (check == 3'd7) begin
                    state <= SDECIDE;
                end else begin
                    check <= check + 3'd1;
                end

            end else if (state == SDECIDE) begin
                if (game_map[cell_index]) begin
                    modi_map[cell_index] <=
                        (neighbor_count == 4'd2) ||
                        (neighbor_count == 4'd3);
                end else begin
                    modi_map[cell_index] <=
                        (neighbor_count == 4'd3);
                end

                if (cell_index == 63) begin
                    cell_index <= 0;
                    state <= SCOPY;
                end else begin
                    cell_index <= cell_index + 1;
                    state <= SRUN;
                end

            end else if (state == SCOPY) begin
                game_map[cell_index] <= modi_map[cell_index];

                if (cell_index == 63) begin
                    cell_index <= 0;
                    state <= SRUN;
                end else begin
                    cell_index <= cell_index + 1;
                end
            end
        end
    end

    assign uo_out  = rng[7:0];
    assign uio_out = rng[15:8];

endmodule
