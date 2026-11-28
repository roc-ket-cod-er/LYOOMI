/* tb.v */

/* run using `iverilog -o simulation.vvp project.v tb.v ; vvp simulation.vvp ; gtkwave wave.vcd` */

/* LEDs are XL-0807RGBC-2812B */

`timescale 1ns/1ps

module tb;
    wire [/*255*/63:0] game_map_debug = {
        dut.game_map[63], dut.game_map[62], dut.game_map[61], dut.game_map[60],
        dut.game_map[59], dut.game_map[58], dut.game_map[57], dut.game_map[56],
        dut.game_map[55], dut.game_map[54], dut.game_map[53], dut.game_map[52],
        dut.game_map[51], dut.game_map[50], dut.game_map[49], dut.game_map[48],
        dut.game_map[47], dut.game_map[46], dut.game_map[45], dut.game_map[44],
        dut.game_map[43], dut.game_map[42], dut.game_map[41], dut.game_map[40],
        dut.game_map[39], dut.game_map[38], dut.game_map[37], dut.game_map[36],
        dut.game_map[35], dut.game_map[34], dut.game_map[33], dut.game_map[32],
        dut.game_map[31], dut.game_map[30], dut.game_map[29], dut.game_map[28],
        dut.game_map[27], dut.game_map[26], dut.game_map[25], dut.game_map[24],
        dut.game_map[23], dut.game_map[22], dut.game_map[21], dut.game_map[20],
        dut.game_map[19], dut.game_map[18], dut.game_map[17], dut.game_map[16],
        dut.game_map[15], dut.game_map[14], dut.game_map[13], dut.game_map[12],
        dut.game_map[11], dut.game_map[10], dut.game_map[9], dut.game_map[8],
        dut.game_map[7], dut.game_map[6], dut.game_map[5], dut.game_map[4],
        dut.game_map[3], dut.game_map[2], dut.game_map[1], dut.game_map[0]
    };

    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] ui_in = 0;
    reg [7:0] uio_in = 0;

    reg rc_delay;

    // wire [15:0] result;
    wire [7:0] upper_result;
    wire [7:0] lower_result;
    wire [7:0] oe;

    wire led_drive_signal;

    reg expected_map [63:0];
    reg next_expected [63:0];
    reg reference_ready = 0;

    integer x, y;
    integer nx, ny;
    integer count;
    integer i;
    integer errors;

    tt_um_GOL dut(
        .ui_in(ui_in),
        .uio_in(uio_in),
        .uio_out(upper_result),
        .uio_oe(oe),
        .ena(1'b1),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(lower_result)
    );

    always #62.5 clk = ~clk;
    always @(*) ui_in[0] = rc_delay;

    // assign result = {upper_result, lower_result};
    assign led_drive_signal = lower_result[0];

    task print_grid;
        integer x, y;
            begin
                for (y = 0; y < 8; y = y + 1) begin
                    for (x = 0; x < 8; x = x + 1) begin
                        if (dut.game_map[x + y*8])
                            $write("#");
                        else
                            $write(".");
                    end
                    $display("");
                end
                $display("");
            end
    endtask

    task calculate_expected;
        begin
            for (y = 0; y < 8; y = y + 1) begin
                for (x = 0; x < 8; x = x + 1) begin
                    count = 0;
                    for (ny = -1; ny <= 1; ny = ny + 1) begin
                        for (nx = -1; nx <= 1; nx = nx + 1) begin
                            if (nx != 0 || ny != 0) begin
                                if (expected_map[((y + ny + 8) % 8) * 8   + ((x + nx + 8) % 8)])
                                    count = count + 1;
                            end
                        end
                    end

                    if (expected_map[x + y*8])
                        next_expected[x + y*8] = (count == 2 || count == 3);
                    else
                        next_expected[x + y*8] = (count == 3);

                end
            end
        end
    endtask

    task compare_maps;
        begin
            errors = 0;

            for (i = 0; i < 64; i = i + 1) begin
                if (next_expected[i] !== dut.game_map[i]) begin
                    errors = errors + 1;

                    $display("ERROR at cell %0d: expected %b, got %b", i, next_expected[i], dut.game_map[i]);
                end
            end

            if (errors == 0)
                $display("PASS: All 64 cells match!");
            else
                $display("FAIL: %0d mismatches!", errors);
        end
    endtask

    always @(posedge clk) begin
        // Capture the initial grid after initialization finishes
        if (!reference_ready && dut.state == 3'b001 && dut.cell_index == 63) begin
            #1;

            for (i = 0; i < 64; i = i + 1)
                expected_map[i] = dut.game_map[i];

            reference_ready = 1;

            $display("Initial reference grid captured.");
        end

        // Check after the ASIC finishes copying a generation
        else if (reference_ready &&
                dut.state == 3'b011 &&
                dut.cell_index == 63) begin

            #1;

            calculate_expected();
            compare_maps();

            // Advance the reference to the next generation
            for (i = 0; i < 64; i = i + 1)
                expected_map[i] = next_expected[i];             // stupid verilog making me have to do it one bit at a time

            print_grid();
        end
    end


    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb);

        /* Reset */
        rst_n = 0;
        rc_delay = 0;

        #4000;          // 4 µs

        /* Begin */
        rst_n = 1;

        #6000;          // 6 µs
        rc_delay = 1;

        #5000000;        // 5 ms

        $finish;
    end
endmodule