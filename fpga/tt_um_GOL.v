/*
 * Copyright (c) 2026 Madhav Garg
 * SPDX-License-Identifier: Apache-2.0
 */

 // Code is optimized for the XL-0807RGBC-2812B-S.

`default_nettype none

/* code takes 8.74ms to calculate/output, waits for 150 / 300 / 600 / 1200ms resulting in 100 ~ 13 fps (including 16 dimming stages)*/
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
    reg ready;  // high: high-z; low: 0;
    reg reseed;  // high: high-z; low: 0;

    // Enable all IOs as inputs/high-z (and if any is later driven it will be low).
    assign uio_oe  = {1'b0, 1'b0, 1'b0, 1'b0, ~reseed, 1'b0, 1'b0, ~ready};
    assign uio_out = {1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

    // List all unused inputs to prevent warnings
    wire _unused = &{ena, uio_in[7:3], 1'b0};

    /* IO map:

    // UI:
    [0]     : RC Delay
    [1]     : play/pause (play is high)
    [2:3]   : brightness of LEDs (00 = brightest, 11 = dimmest)
    [4:5]   : speed of simulation (00 = slowest [1200ms], 11 = fastest[150ms])
    [6]     : data input from left
    [7]     : data input from right

    // UIO:
    [0]     : input sync
    [1]     : data input from above
    [2]     : data input from below
    [3]     : reset sync
    [4]     : unused
    [5]     : unused
    [6]     : unused
    [7]     : unused

    // UO:
    [0]     : LED drive
    [1]     : data output for above
    [2]     : data output for below
    [3]     : data output for left
    [4]     : data output for right
    [5]     : unused
    [6]     : unused
    [7]     : unused

    */

    wire       rc_delay     = ui_in[0];
    wire       play_raw     = ui_in[1];
    wire [1:0] bright_raw   = ui_in[3:2];
    wire [1:0] speed_raw    = ui_in[5:4];

    wire is_ready_raw = uio_in[0];
    wire reset_now_raw = uio_in[3];

    wire up_pin_raw    = uio_in[1];
    wire down_pin_raw  = uio_in[2];
    wire left_pin_raw  = ui_in[6];
    wire right_pin_raw = ui_in[7];

    reg led_drive;
    reg up_pin_out;
    reg down_pin_out;
    reg left_pin_out;
    reg right_pin_out;

    // drive outputs
    assign uo_out[0] = led_drive;
    assign uo_out[1] = up_pin_out;
    assign uo_out[2] = down_pin_out;
    assign uo_out[3] = left_pin_out;
    assign uo_out[4] = right_pin_out;

    assign uo_out[7:5] = 3'b000;

	/* Make registers */
	reg [15:0] rng;				// make a register as the random number generator at any point of time
	reg [2:0] state;			// Allow there to be many states

    reg [15:0] grid_hash;                   // a 'hash' of the current board
    reg [15:0] last_grid_hash;              // signature of previous generation
    reg [15:0] last2_grid_hash;             // signature of 2 generations ago

    reg [23:0] counter;         // 24 bit (16 777 216 state) counter!
	reg [07:0] cell_index;		// make a register to hold the cell that we are modifying's index
    reg [03:0] dim_amount;      // register holds how much the leds have been dimmed

    reg [3:0] neighbor_count;   // Register to hold the amount of neighbors.
	reg [2:0] check;			// Keeps track of how many neighbors we've checked

    reg rc_sync1;               // syncronization register
    reg rc_sync2;               // syncronization register
	reg last_rc;				// hold the last rc state

    reg playbuff;               // syncronization register
    reg play;                   // syncronization register

    reg is_ready_buff;          // syncronization register
    reg is_ready;               // syncronization register

    reg reset_buff;             // syncronization register
    reg reset_now;              // syncronization register

    reg [1:0] brightbuff;       // syncronization register
    reg [1:0] brightness;       // syncronization register

    reg [1:0] speedbuff;        // syncronization register
    reg [1:0] speed;            // syncronization register

    reg started;

    // The neighbor map looks like this:
    /* 0 1 2 */
    /* 3 X 4 */
    /* 5 6 7 */

    localparam SINIT   = 3'b000;
    localparam SCHECK  = 3'b001;
    localparam SDECIDE = 3'b010;
    localparam SWRITE  = 3'b011;
    localparam SWAIT   = 3'b100;
    localparam SCOMMS  = 3'b101;
    // localparam SXXX    = 3'b110;
    localparam SIDLE   = 3'b111;

    // brighter versions
    // localparam raw_white = 24'hFFFFFF;  // max brightness white
    localparam green = 24'hA80028;  // Bright Mint Emerald  (G:A8, R:00, B:28)
    localparam blue  = 24'h3800D8;  // Electric Sky Blue    (G:38, R:00, B:D8)
    localparam red   = 24'h00A8B4;  // Electric Purple      (G:00, R:A8, B:B4)
    localparam black     = 24'h000000;  // Off

    localparam dead = 2'b00;       // dead
    localparam newb = 2'b01;       // new born
    localparam nei2 = 2'b10;       // two neighbors
    localparam nei3 = 2'b11;       // three neighbors

    localparam CYCLE_LEN = 4'd10;

    localparam hi0  = 4'd2;         // 375 ns high
    localparam low0 = CYCLE_LEN;    // 1000 ns low

    localparam hi1  = 4'd7;         // 1000 ns high
    localparam low1 = CYCLE_LEN;    // 375 ns low

    localparam readhi1 = 4'd5;      // 625 ns high (5 cycles)

    reg [1:0] game_map   [255:0];    // 16x16 Game of Life grid
    reg [1:0] last_map   [255:0];    // 16x16 grid for the last state of the game of life (for dimming)

    reg [17:0] game_map_history;     // holds the game_map's history for last few areas (W+2 bits).
    reg neighbor_state;              // the neighbor's state

    reg up_pin;
    reg down_pin;
    reg left_pin;
    reg right_pin;
    reg up_pin_buff;
    reg down_pin_buff;
    reg left_pin_buff;
    reg right_pin_buff;
    
    reg [3:0] rx_timer;     // replaces the old individual rx timers
    reg [3:0] tx_timer;     // replaces the old tx timers

    reg [4:0] tx_bit_index;     // the index for which bit is being sent rn

    reg active_rx_pin;           // holds the value of the active rx pin
    reg [1:0] transfdir;         // tells us which way we are transmitting from (0 -> up, 1 -> down, 2 -> left, 3 -> right)

    reg [15:0] up_data;
    reg [15:0] down_data;
    reg [17:0] left_data;
    reg [17:0] right_data;

    reg [7:0] alive_count;                  // counts the amount alive
    reg [7:0] last_alive_count;             // counts the amount alive last time
    reg [7:0] last2_alive_count;            // counts the amount alive last to last time

    reg [5:0] stagnant_counter;             // counts the frames for which CRC is the same
    reg [10:0] stagnant_counter2;            // counts the frames for which no change in alive count

    // Calculate the index of a neighbor, wrapping X and Y independently
    function [7:0] neighbor_index;
        input [7:0] center;
        input [2:0] n;

        reg [3:0] ox;
        reg [3:0] oy;
        reg [3:0] nx;
        reg [3:0] ny;

        begin
            ox = center[3:0];		// Its really cool because these bits are effectively x16, so we'll do that later
            oy = center[7:4];		// But the Y (right) bits are just normal!

            nx = ox;
            ny = oy;

            // Takes in numbers 0~7 and then converts them to what they correspond to, shifting x/y as required
            case (n)
                3'd0: begin nx = ox - 4'd1; ny = oy - 4'd1; end
                3'd1: begin nx = ox;        ny = oy - 4'd1; end
                3'd2: begin nx = ox + 4'd1; ny = oy - 4'd1; end
                3'd3: begin nx = ox - 4'd1; ny = oy;        end
                3'd4: begin nx = ox + 4'd1; ny = oy;        end
                3'd5: begin nx = ox - 4'd1; ny = oy + 4'd1; end
                3'd6: begin nx = ox;        ny = oy + 4'd1; end
                3'd7: begin nx = ox + 4'd1; ny = oy + 4'd1; end
            endcase

            neighbor_index = {ny, nx};      // Concentrate y/x back into the index, really cheap multiplication by 16 lol
        end
    endfunction

    // Generates WS2812B bit timing at 8 MHz (125 ns per tick)
    /* 1'b1 if done, 1'b0 otherwise */
    function bit_done;
        input [3:0] bit_timer;

        if (bit_timer >= CYCLE_LEN)
            bit_done = 1'b1;
        else
            bit_done = 1'b0;
    endfunction

    /* input of value_to_read and [3:0] bit_timer */
    /* returns {bit_done[5], value[4], next_bit_timer[3:0]} */
    function [5:0] read_bit;
        input       value_to_read;
        input [3:0] bit_timer;

        if (value_to_read) begin
            read_bit = {2'b00, bit_timer + 4'd1};
        end else if (bit_timer == 4'd0) begin
            read_bit = 6'b0;
        end else begin
            // if its 750 ns or more (typ will be 1000 ns, so 250 ns buffer)
            // if its less than 750 ns (typ will be 375, so 375 ns bufffer)
            read_bit = {1'b1, (bit_timer >= readhi1), 4'd0};
        end
    endfunction

    /* returns ([5]: done_bit) ([4]: drive_value) ([3:0]: bit timer) */
    function [5:0] write_bit;
        input       bit_to_write;
        input [3:0] bit_timer;

        if (bit_to_write) begin
            if (bit_timer <= hi1) begin
                write_bit = {1'b0, 1'b1, bit_timer + 4'd1};
            end else begin
                if (bit_timer >= low1)
                    write_bit = {1'b1, 1'b0, 4'd0};
                else
                    write_bit = {1'b0, 1'b0, bit_timer + 4'd1};
            end
        end else begin
            if (bit_timer <= hi0) begin
                write_bit = {1'b0, 1'b1, bit_timer + 4'd1};
            end else begin
                if (bit_timer >= low0)
                    write_bit = {1'b1, 1'b0, 4'd0};
                else
                    write_bit = {1'b0, 1'b0, bit_timer + 4'd1};
            end
        end
    endfunction

    /* returns {bit_done[10], led_out[9], next_bit_timer[8:5], bit_id[4:0]} */
    function [10:0] write_color;
        input [23:0] color;
        input [04:0] bit_id;
        input [03:0] bit_timer;

        if (bit_done(bit_timer)) begin
            write_color = {2'b10, 4'b0, bit_id + 5'd1};
        end else begin
            write_color = {write_bit(color[5'd23 - bit_id], bit_timer), bit_id};
        end
    endfunction

    function [7:0] fade_channel;
        input [7:0] channel;
        input [3:0] shift;

        case (shift)
            4'd00: fade_channel = channel;                                              // 100%
            4'd01: fade_channel = (channel >> 1) + (channel >> 2) + (channel >> 3);     // 87.5%  (-12.5%)
            4'd02: fade_channel = (channel >> 1) + (channel >> 2);                      // 75.0%  (-12.5%)
            4'd03: fade_channel = (channel >> 1) + (channel >> 3);                      // 62.5%  (-12.5%)
            4'd04: fade_channel = (channel >> 1);                                       // 50.0%  (-12.5%)
            4'd05: fade_channel = (channel >> 2) + (channel >> 3) + (channel >> 4);     // 43.8%  (-06.25%)
            4'd06: fade_channel = (channel >> 2) + (channel >> 3);                      // 37.5%  (-06.25%)
            4'd07: fade_channel = (channel >> 2) + (channel >> 4);                      // 31.3%  (-06.25%)
            4'd08: fade_channel = (channel >> 2);                                       // 25.0%  (-06.25%)
            4'd09: fade_channel = (channel >> 3) + (channel >> 4) + (channel >> 5);     // 21.9%  (-03.1%)
            4'd10: fade_channel = (channel >> 3) + (channel >> 4);                      // 18.8%  (-03.1%)
            4'd11: fade_channel = (channel >> 3) + (channel >> 5);                      // 15.6%  (-03.1%)
            4'd12: fade_channel = (channel >> 3);                                       // 12.5%  (-03.1%)
            4'd13: fade_channel = (channel >> 4);                                       // 06.25%
            4'd14: fade_channel = (channel >> 5);                                       // 03.13%
            4'd15: fade_channel = 8'd0;                                                 // 00%
        endcase
    endfunction

    function [7:0] cross_fade_channel;
        input [7:0] channelA;
        input [7:0] channelB;
        input [3:0] shift;

        cross_fade_channel = fade_channel(channelA, shift) + channelB - fade_channel(channelB, shift);
    endfunction

    function [23:0] cross_fade_color;
        input [23:0] colorA;
        input [23:0] colorB;
        input [03:0] shift;

        cross_fade_color = {
            cross_fade_channel(colorA[23:16], colorB[23:16], shift),
            cross_fade_channel(colorA[15:8], colorB[15:8], shift),
            cross_fade_channel(colorA[7:0], colorB[7:0], shift)
        };
    endfunction

    function [23:0] dim_color;
        input [23:0] color;
        input [03:0] shift;

        dim_color = cross_fade_color(color, black, shift);
    endfunction

    // different speeds! higher speed = faster run
    wire [23:0] cycles_to_wait = 9_600_000 >> speed;

    reg  [23:0] px_color;
    wire [10:0] write_result = write_color(px_color, counter[8:4], counter[3:0]);

    wire [1:0] current_cell_state = game_map[cell_index];
    wire [1:0] last_cell_state = last_map[cell_index];

    wire [7:0] nbr_idx       = neighbor_index(cell_index, check);
    wire [4:0] history_index = cell_index[4:0] - nbr_idx[4:0] - 5'd1;

    reg tx_bit_value;
    wire [5:0] rx_result = read_bit(active_rx_pin, rx_timer);
    wire [5:0] tx_result = write_bit(tx_bit_value, tx_timer);

    // helpers
    wire [3:0] tx_row = tx_bit_index[3:0] - 4'd1;

    wire [5:0] stagnant_limit = (6'd4 << speed) - 6'd1;
    wire [10:0] stagnant_limit2 = (11'd256 << speed) - 11'd1;

    wire up_wrap    = cell_index[7:4] == 4'd00 && nbr_idx[7:4] == 4'd15;
    wire down_wrap  = cell_index[7:4] == 4'd15 && nbr_idx[7:4] == 4'd00;
    wire left_wrap  = cell_index[3:0] == 4'd00 && nbr_idx[3:0] == 4'd15;
    wire right_wrap = cell_index[3:0] == 4'd15 && nbr_idx[3:0] == 4'd00;

    always @(*) begin
        begin : color_mixing
            px_color = 24'd0;

            if (current_cell_state == nei2) begin
                if (last_map[cell_index] == nei2)
                    px_color = dim_color(green, {brightness, 2'd00});
                else
                    px_color = dim_color(
                        cross_fade_color(
                            (last_cell_state == nei3) ? red : blue,
                            green,
                            dim_amount
                        ),
                        {brightness, 2'd00}
                    );

            end else if (current_cell_state == nei3) begin
                if (last_map[cell_index] == nei3)
                    px_color = dim_color(red, {brightness, 2'd00});
                else
                    px_color = dim_color(
                        cross_fade_color(
                            (last_cell_state == nei2) ? green : blue,
                            red,
                            dim_amount
                        ),
                        {brightness, 2'd00}
                    );

            end else if (current_cell_state == newb) begin
                px_color = dim_color(dim_color(blue,  {brightness, 2'd00}), 4'd15-dim_amount);
            
            end else if (current_cell_state == dead) begin
                if (last_map[cell_index] == dead) begin
                    px_color = black;
                end else begin
                    px_color = dim_color(
                        dim_color(
                            (last_cell_state == nei2) ? green :
                            (last_cell_state == nei3) ? red : blue,
                            dim_amount
                        ),
                        {brightness, 2'd00}
                    );
                end
            end
        end

        case (transfdir)
            // recall from the neighbor index function that the format is {y, x}
            2'd0: begin
                tx_bit_value = (game_map[{4'd00, tx_bit_index[3:0]}] != dead);    // top row, so y=00
                active_rx_pin = down_pin;

            end 2'd1: begin 
                tx_bit_value = (game_map[{4'd15, tx_bit_index[3:0]}] != dead);    // bottom row, so y=15
                active_rx_pin = up_pin;

            end 2'd2: begin
                active_rx_pin = right_pin;

                if (tx_bit_index == 5'd0)
                    tx_bit_value = up_data[0];
                else if (tx_bit_index == 5'd17)
                    tx_bit_value = down_data[0];
                else
                    tx_bit_value = (game_map[{tx_row, 4'd00}] != dead);    // leftmost row, so x=00
                
            end 2'd3: begin
                active_rx_pin = left_pin;

                if (tx_bit_index == 5'd0)
                    tx_bit_value = up_data[15];
                else if (tx_bit_index == 5'd17)
                    tx_bit_value = down_data[15];
                else
                    tx_bit_value = (game_map[{tx_row, 4'd15}] != dead);    // rightmost row, so x=15
            end
        endcase

        begin : set_neighbor_state
            // looking left from leftmost row
            if (left_wrap) begin
                if (nbr_idx[7:4] == 4'd0 && down_wrap) begin
                    neighbor_state = left_data[17];
                end else if (nbr_idx[7:4] == 4'd15 && up_wrap) begin
                    neighbor_state = left_data[0];
                end else begin
                    neighbor_state = left_data[{1'b0, nbr_idx[7:4]} + 5'd1];
                end

            // looking right from the rightmost row
            end else if (right_wrap) begin
                if (nbr_idx[7:4] == 4'd0 && down_wrap) begin
                    neighbor_state = right_data[17];
                end else if (nbr_idx[7:4] == 4'd15 && up_wrap) begin
                    neighbor_state = right_data[0];
                end else begin
                    neighbor_state = right_data[{1'b0, nbr_idx[7:4]} + 5'd1];
                end

            // looking down from bottom row
            end else if (down_wrap) begin
                neighbor_state = down_data[nbr_idx[3:0]];

            // looking up from top row
            end else if (up_wrap) begin
                neighbor_state = up_data[nbr_idx[3:0]];

            // if its before (already modified)
            end else if (nbr_idx < cell_index) begin
                neighbor_state = game_map_history[history_index];

            // otherwise if its a normal square just do normal stuff
            end else begin
                neighbor_state = (game_map[nbr_idx] == dead) ? 1'b0 : 1'b1;
            end
        end
    end

    /* Main Clock Loop */
    always @(posedge clk) begin : mainloop
        /* Update the LFSR RNG */
        rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};

        // Update syncronization registers
        begin : syncronization
            rc_sync1 <= rc_delay;
            rc_sync2 <= rc_sync1;
            last_rc  <= rc_sync2;

            playbuff <= play_raw;
            play     <= playbuff;

            speedbuff <= speed_raw;
            speed     <= speedbuff;

            brightbuff <= bright_raw;
            brightness <= brightbuff;

            is_ready_buff <= is_ready_raw;
            is_ready <= is_ready_buff;

            reset_buff <= reset_now_raw;
            reset_now <= reset_buff;

            up_pin_buff <= up_pin_raw;
            down_pin_buff <= down_pin_raw;
            left_pin_buff <= left_pin_raw;
            right_pin_buff <= right_pin_raw;

            up_pin <= up_pin_buff;
            down_pin <= down_pin_buff;
            left_pin <= left_pin_buff;
            right_pin <= right_pin_buff;
        end

        /* Synchronous Reset */
        if (!rst_n) begin
            rng                 <= 16'h0A0A;
            counter             <= 24'd0;
            right_data          <= 18'd0;
            left_data           <= 18'd0;
            down_data           <= 16'd0;
            up_data             <= 16'd0;
            grid_hash           <= 16'h0A0A;
            last_grid_hash      <= 16'd0;
            last2_grid_hash     <= 16'd0;
            stagnant_counter2   <= 10'd0;
            cell_index          <= 8'd0;
            alive_count         <= 8'd0;
            last_alive_count    <= 8'd0;
            last2_alive_count   <= 8'd0;
            stagnant_counter    <= 6'd0;
            tx_bit_index        <= 5'd0;
            neighbor_count      <= 4'd0;
            rx_timer            <= 4'd0;
            tx_timer            <= 4'd0;
            transfdir           <= 2'd0;
            dim_amount          <= 4'd0;
            check               <= 3'd0;
            brightbuff          <= 2'b0;
            brightness          <= 2'b0;
            speedbuff           <= 2'b0;
            speed               <= 2'b0;
            rc_sync1            <= 1'b0;
            rc_sync2            <= 1'b0;
            last_rc             <= 1'b0;
            playbuff            <= 1'b0;
            play                <= 1'b0;
            is_ready_buff       <= 1'b0;
            is_ready            <= 1'b0;
            reset_now           <= 1'b0;
            reset_buff          <= 1'b0;
            reseed              <= 1'b0;
            up_pin_out          <= 1'b0;
            down_pin_out        <= 1'b0;
            left_pin_out        <= 1'b0;
            right_pin_out       <= 1'b0;
            started             <= 1'b0;
            ready               <= 1'b0;
            up_pin              <= 1'b0;
            down_pin            <= 1'b0;
            left_pin            <= 1'b0;
            right_pin           <= 1'b0;
            led_drive           <= 1'b0;
            up_pin_buff         <= 1'b0;
            down_pin_buff       <= 1'b0;
            left_pin_buff       <= 1'b0;
            right_pin_buff      <= 1'b0;

            state <= SIDLE;
        end
        /* Start initialization on synchronized rising edge of RC delay */
        else if (!last_rc && rc_sync2 && !started) begin
            state      <= SINIT;
            cell_index <= 8'd0;
            started    <= 1'b1;
        end
        else begin
            if (state == SINIT) begin
                game_map[cell_index] <= (rng[0] & rng[5] & (rng[10]|rng[15])) ? newb : dead;
                last_map[cell_index] <= dead;

                if (cell_index == 8'd255) begin
                    reseed              <= 1'b0;
                    cell_index          <= 8'd0;
                    check               <= 3'd0;
                    neighbor_count      <= 4'd0;
                    stagnant_counter    <= 6'd0;
                    stagnant_counter2   <= 10'd0;
                    grid_hash           <= 16'h0A0A;
                    last_grid_hash      <= 16'd0;
                    last2_grid_hash     <= 16'd0;
                    alive_count         <= 8'd0;
                    state               <= SWAIT;
                    dim_amount          <= 4'd15;
                    counter             <= 24'd100;
                end else begin
                    cell_index <= cell_index + 8'd1;
                end

            end else if (state == SCHECK) begin
                if (neighbor_state)
                    neighbor_count <= neighbor_count + 4'd1;

                if (check == 3'd7) begin
                    state <= SDECIDE;
                end else begin
                    check <= check + 3'd1;
                end

            end else if (state == SDECIDE) begin
                last_map[cell_index] <= current_cell_state;
                game_map_history <= {game_map_history[16:0], (current_cell_state != dead)};

                if (current_cell_state != dead) begin
                    /* if its alive */
                    if (neighbor_count == 4'd2) begin
                        game_map[cell_index] <= nei2;      // make it green if there are two neighbors
                        alive_count <= alive_count + 8'd1;
                        grid_hash <= {grid_hash[14:0], grid_hash[15] ^ grid_hash[13] ^ grid_hash[12] ^ grid_hash[10] ^ 1'b1};
                    end else if (neighbor_count == 4'd3) begin
                        game_map[cell_index] <= nei3;      // make it red if there are three neighbors (i think its more likely to die)
                        alive_count <= alive_count + 8'd1;
                        grid_hash <= {grid_hash[14:0], grid_hash[15] ^ grid_hash[13] ^ grid_hash[12] ^ grid_hash[10] ^ 1'b1};
                    end else begin
                        game_map[cell_index] <= dead;
                        grid_hash <= {grid_hash[14:0], grid_hash[15] ^ grid_hash[13] ^ grid_hash[12] ^ grid_hash[10]};
                    end
                end else begin
                    if (neighbor_count == 4'd3) begin
                        game_map[cell_index] <= newb;      // make it blue if it just got revived
                        alive_count <= alive_count + 8'd1;
                        grid_hash <= {grid_hash[14:0], grid_hash[15] ^ grid_hash[13] ^ grid_hash[12] ^ grid_hash[10] ^ 1'b1};
                    end else begin
                        game_map[cell_index] <= dead;
                        grid_hash <= {grid_hash[14:0], grid_hash[15] ^ grid_hash[13] ^ grid_hash[12] ^ grid_hash[10]};
                    end
                end

                if (cell_index == 8'd255) begin
                    dim_amount <= 4'd0;
                    cell_index <= 8'd0;
                    counter    <= 24'd0;
                    state      <= SWRITE;
                end else begin
                    cell_index <= cell_index + 8'd1;
                    check          <= 3'd0;
                    neighbor_count <= 4'd0;
                    state          <= SCHECK;
                end

            // takes ~8448 µs per write, plus minimum 200 µs wait
            end else if (state == SWRITE) begin
                // counter will always equal 24'd0 on the first loop.
                // counter[8:4]  -> LED data bit index (0..23, GRB MSB first)
                // counter[3:0]  -> Bit timing counter (0..10)

                counter[8:4] <= write_result[4:0];      // bit_id
                counter[3:0] <= write_result[8:5];      // next_bit_timer
                led_drive    <= write_result[9];

                if (counter[8:4] == 5'd23 && write_result[10]) begin
                    // If the next bit of the color string is the 25th (remember 0 is 1)
                    if (cell_index == 8'd255) begin
                        // If its also the 256th LED, then go onto LED reset
                        cell_index  <= 8'd0;
                        counter     <= 24'd67_584;    // compenstates for the 11 cycles per bit, 24 bits per led, and then 256 LEDs: 11 * 24 * 256
                        state       <= SWAIT;

                        if (dim_amount == 4'd0) begin
                            alive_count       <= 8'd0;
                            last_alive_count  <= alive_count;
                            last2_alive_count <= last_alive_count;

                            grid_hash       <= 16'h0A0A;
                            last_grid_hash  <= grid_hash;
                            last2_grid_hash <= last_grid_hash;
                            
                            if (grid_hash == last_grid_hash || grid_hash == last2_grid_hash) begin
                                // exact repeat (still life / period-2): fast reseed
                                if (stagnant_counter < stagnant_limit)
                                    stagnant_counter <= stagnant_counter + 6'd1;
                                else
                                    reseed <= 1'b1;
                            end else if (alive_count == last_alive_count || alive_count == last2_alive_count) begin
                                // same population but the pattern is moving (glider etc.): slow reseed
                                stagnant_counter <= 6'd0;
                                if (stagnant_counter2 < stagnant_limit2)
                                    stagnant_counter2 <= stagnant_counter2 + 11'd1;
                                else
                                    reseed <= 1'b1;
                            end else begin
                                stagnant_counter  <= 6'd0;
                                stagnant_counter2 <= 11'd0;
                            end
                        end
                    end else begin
                        // otherwise go to the next led!
                        cell_index <= cell_index + 8'd1;
                        counter    <= 24'd0;
                    end
                end

            end else if (state == SWAIT) begin
                led_drive <= 1'b0;
                counter   <= counter + 24'd1;

                if (counter >= cycles_to_wait >> 4)
                    if (dim_amount == 4'd15) begin
                        ready <= 1'b1;
                    end else begin
                        dim_amount <= dim_amount + 4'd1;
                        cell_index <= 8'd0;
                        counter    <= 24'd0;
                        state      <= SWRITE;
                    end

                // only is_ready needs to be checked because that pin is controlled by ready and is_ready will never go high unless released by `ready`
                if (is_ready && play) begin
                    state          <= SCOMMS;
                    counter        <= 24'd100;
                    check          <= 3'd0;
                    neighbor_count <= 4'd0;

                    up_data <= 16'd0;
                    down_data <= 16'd0;
                    left_data <= 18'd0;
                    right_data <= 18'd0;
                end
            
            end else if (state == SCOMMS) begin
                counter <= counter + 24'd1;
                if (counter == 24'd20) begin
                    if (transfdir == 2'd3)
                        state <= reset_now ? SINIT : SCHECK;
                    else
                        counter <= 24'd100;
                    transfdir <= transfdir + 2'd1;
                    tx_bit_index <= 5'd0;

                // only run if the counter hasn't been set to zero for waiting
                end else if (counter > 24'd99) begin
                    if (counter == 24'd116)
                        ready <= 1'b0;
                    /* writing */
                    tx_timer <= tx_result[3:0];

                    up_pin_out    <= 1'b0;
                    down_pin_out  <= 1'b0;
                    left_pin_out  <= 1'b0;
                    right_pin_out <= 1'b0;

                    case (transfdir)
                        // recall from the neighbor index function that the format is {y, x}
                        2'd0: up_pin_out    <= tx_result[4];
                        2'd1: down_pin_out  <= tx_result[4];
                        2'd2: left_pin_out  <= tx_result[4];
                        2'd3: right_pin_out <= tx_result[4];
                    endcase

                    if (tx_result[5]) begin
                        tx_bit_index <= tx_bit_index + 5'b1;
                        if ((tx_bit_index == 5'd15 && transfdir < 2'd2) || tx_bit_index == 5'd17) begin
                            counter <= 24'd0;
                        end
                    end
                end

                /* reading (always runns)*/
                rx_timer <= rx_result[3:0];

                if (rx_result[5]) begin
                    case (transfdir)
                        2'd0: down_data  <= {rx_result[4], down_data [15:1]};       // inputs the new bit at the index 15
                        2'd1: up_data    <= {rx_result[4], up_data   [15:1]};       // inputs the new bit at the index 15
                        2'd2: right_data <= {rx_result[4], right_data[17:1]};       // inputs the new bit at the index 15
                        2'd3: left_data  <= {rx_result[4], left_data [17:1]};       // inputs the new bit at the index 15
                    endcase
                end
            end
        end
    end
endmodule
