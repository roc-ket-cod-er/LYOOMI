/* local_tb.v */

/* run using `iverilog -o test/simulation.vvp src/project.v test/local_tb.v ; vvp test/simulation.vvp ; gtkwave test/wave.vcd` */

/* LEDs are XL-0807RGBC-2812B-S */

`timescale 1ns/1ps

module tb;
    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] ui_in = 0;
    reg [7:0] uio_in = 0;

    wire [7:0] uio_out;
    wire [7:0] uo_out;
    wire [7:0] oe;

    // Functional verification registers
    reg expected_map [255:0];
    reg next_expected [255:0];
    reg reference_ready = 0;

    // WS2812B Behavioral LED Strip Receiver state
    reg [23:0] led_strip [255:0]; // Stored as {G[7:0], R[7:0], B[7:0]}
    reg [23:0] shift_reg = 24'd0;

    integer bit_cnt = 0;
    integer led_cnt = 0;
    integer gen_cnt = 0;
    integer step_cnt = 0;

    realtime t_rise = 0;
    realtime t_fall = 0;
    realtime high_width = 0;

    integer x, y;
    integer nx, ny;
    integer count;
    integer i;
    integer errors;

    tt_um_GOL dut (
        .ui_in(ui_in),
        .uio_in(uio_in),
        .uio_out(uio_out),
        .uio_oe(oe),
        .ena(1'b1),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(uo_out)
    );

    always #62.5 clk = ~clk;

    reg rc_delay = 0;
    reg play = 0;
    reg [1:0] play_speed = 2'b11;

    wire led_drive_signal = uo_out[0];

    wire up_data_out = uo_out[1];
    wire down_data_out = uo_out[2];
    wire left_data_out = uo_out[3];
    wire right_data_out = uo_out[4];

    wire up_data_in = down_data_out;
    wire down_data_in = up_data_out;
    wire left_data_in = right_data_out;
    wire right_data_in = left_data_out;

    always @(*) begin
        //            [7]            [6]          [5:4]     [3:2]   [1]    [0]
        ui_in  = {right_data_in, left_data_in, play_speed, 2'b00, play, rc_delay};

        //        [7:3]    [2]          [1]        [0]
        uio_in = {5'd0, down_data_in, up_data_in, ~oe[0]};   // Open-drain wired-AND pull-up: goes high only when DUT sets ready=1 (oe[0]=0)
    end

    // -------------------------------------------------------------------------
    // WS2812B Wire Decoder & TrueColor Terminal Renderer
    // -------------------------------------------------------------------------
    task print_led_strip;
        integer px, py;
        reg [23:0] grb;
        reg [7:0] r, g, b;
        begin
            $display("=== LATCHED LED GEN %0d | DIM STEP %0d ===", gen_cnt, step_cnt);
            for (py = 0; py < 16; py = py + 1) begin
                for (px = 0; px < 16; px = px + 1) begin
                    grb = led_strip[px + py*16];
                    g = grb[23:16];
                    r = grb[15:8];
                    b = grb[7:0];

                    // if (grb == 24'h000000) begin
                    //     $write("\033[38;2;70;70;70m. \033[0m");
                    // end else begin
                        $write("\033[48;2;%0d;%0d;%0dm  \033[0m", r, g, b);
                    // end
                end
                $display("");
            end
            $display("");
        end
    endtask

    // Measure high pulse widths to decode '0' (~375ns) vs '1' (~1000ns)
    always @(posedge led_drive_signal) begin
        t_rise = $realtime;
    end

    always @(negedge led_drive_signal) begin
        t_fall = $realtime;
        if (t_rise > 0) begin
            high_width = t_fall - t_rise;
            shift_reg = {shift_reg[22:0], (high_width >= 600.0) ? 1'b1 : 1'b0};
            bit_cnt = bit_cnt + 1;

            if (bit_cnt == 24) begin
                if (led_cnt < 256) begin
                    led_strip[led_cnt] = shift_reg;
                end
                led_cnt = led_cnt + 1;
                bit_cnt = 0;
                shift_reg = 24'd0;
            end
        end
    end

    // Detect WS2812B Reset Latch (> 200 us low time)
    always @(negedge led_drive_signal) begin : reset_detector
        #200000;
        if (led_drive_signal == 1'b0 && (led_cnt > 0 || bit_cnt > 0)) begin
            if (led_cnt != 256 || bit_cnt != 0) begin
                $display("WARNING: Incomplete frame latched! Received %0d LEDs and %0d leftover bits.", led_cnt, bit_cnt);
            end
            print_led_strip();
            step_cnt = step_cnt + 1;
            if (step_cnt == 8) begin
                step_cnt = 0;
                gen_cnt = gen_cnt + 1;
            end
            led_cnt = 0;
            bit_cnt = 0;
            shift_reg = 24'd0;
        end
    end

    always @(posedge led_drive_signal) begin
        disable reset_detector;
    end

    // -------------------------------------------------------------------------
    // Internal Reference Model Checker
    // -------------------------------------------------------------------------
    task calculate_expected;
        begin
            for (y = 0; y < 16; y = y + 1) begin
                for (x = 0; x < 16; x = x + 1) begin
                    count = 0;
                    for (ny = -1; ny <= 1; ny = ny + 1) begin
                        for (nx = -1; nx <= 1; nx = nx + 1) begin
                            if (nx != 0 || ny != 0) begin
                                if (expected_map[((y + ny + 16) % 16) * 16 + ((x + nx + 16) % 16)])
                                    count = count + 1;
                            end
                        end
                    end

                    if (expected_map[x + y*16])
                        next_expected[x + y*16] = (count == 2 || count == 3);
                    else
                        next_expected[x + y*16] = (count == 3);
                end
            end
        end
    endtask

    task compare_maps;
        begin
            errors = 0;
            for (i = 0; i < 256; i = i + 1) begin
                if ((next_expected[i] !== 1'b0 && (dut.game_map[i] === dut.dead || dut.game_map[i] === dut.jded)) ||
                    (next_expected[i] === 1'b0 && dut.game_map[i] !== dut.dead && dut.game_map[i] !== dut.jded)) begin
                    errors = errors + 1;
                    $display("ERROR at cell %0d: expected %b, got %b", i, next_expected[i], dut.game_map[i]);
                end
            end

            if (errors == 0)
                $display("PASS: Generation %0d matches all 256 cells!", gen_cnt);
            else
                $display("FAIL: %0d mismatches in Generation %0d!", errors, gen_cnt);
        end
    endtask

    always @(negedge clk) begin
        if (dut.state == 3'b000) begin
            reference_ready = 0;
            step_cnt = 0;
        end
        else if (!reference_ready && dut.state == 3'b001 && dut.cell_index == 8'd0 && dut.check == 3'd0) begin
            for (i = 0; i < 256; i = i + 1)
                expected_map[i] = (dut.game_map[i] != dut.dead);
            reference_ready = 1;
        end
        else if (reference_ready && dut.state == 3'b011 && dut.cell_index == 8'd0 && dut.counter == 24'd0 && dut.dim_amount == 3'd0) begin
            calculate_expected();
            compare_maps();
            for (i = 0; i < 256; i = i + 1)
                expected_map[i] = next_expected[i];
        end
    end

    initial begin
        $dumpfile("test/wave.vcd");
        $dumpvars(0, tb);

        for (i = 0; i < 256; i = i + 1)
            led_strip[i] = 24'd0;

        rst_n = 0;
        rc_delay = 0;
        play = 1;
        #4000;      // 4 us reset

        rst_n = 1;
        #6000;      // 6 us RC delay
        rc_delay = 1;

        #300000000; // 300 ms
        $finish;
    end
endmodule
