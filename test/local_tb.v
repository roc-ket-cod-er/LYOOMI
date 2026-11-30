/* tb.v */

/* run using `iverilog -o test/simulation.vvp src/project.v test/local_tb.v ; vvp test/simulation.vvp ; gtkwave test/wave.vcd` */

/* LEDs are XL-0807RGBC-2812B */

`timescale 1ns/1ps

module tb;
    realtime last_high;
    /*wire [63:0] game_map_debug = {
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
        dut.game_map[11], dut.game_map[10], dut.game_map[9],  dut.game_map[8],
        dut.game_map[7],  dut.game_map[6],  dut.game_map[5],  dut.game_map[4],
        dut.game_map[3],  dut.game_map[2],  dut.game_map[1],  dut.game_map[0]
    };*/

    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] ui_in = 0;
    reg [7:0] uio_in = 0;

    reg rc_delay;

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

    // Override WAIT_CYCLES for fast simulation (312.5 us reset pulse)
    tt_um_GOL #(
        .WAIT_CYCLES(21'd2500)
    ) dut (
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
    assign led_drive_signal = lower_result[0];

    task print_grid;
        integer px, py;
        begin
            for (py = 0; py < 8; py = py + 1) begin
                for (px = 0; px < 8; px = px + 1) begin
                    if (dut.game_map[px + py*8] === 2'b10)
                        $write("G");
                    else if (dut.game_map[px + py*8] === 2'b01)
                        $write("R");
                    else if (dut.game_map[px + py*8] === 2'b11)
                        $write("B");
                    else if (dut.game_map[px + py*8] === 2'b00)
                        $write(".");
                    else
                        $write("X");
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
                                if (expected_map[((y + ny + 8) % 8) * 8 + ((x + nx + 8) % 8)])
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
                if (next_expected[i] !== 1'b0 && dut.game_map[i] === 2'b0 || next_expected[i] === 1'b0 && dut.game_map[i] !== 2'b0) begin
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

always @(negedge clk) begin
        // Capture initial grid right after SINIT writes cell 63 and enters SRUN
        if (!reference_ready && dut.state == 3'b010) begin
            for (i = 0; i < 64; i = i + 1)
                expected_map[i] = dut.game_map[i];

            reference_ready = 1;
            $display("Initial reference grid captured.");
            print_grid();
        end
        // Check on the first cycle of SWRITE for cell 63 (right after SCOPY finishes cell 63)
        else if (reference_ready && dut.state == 3'b110 && dut.cell_index == 63 && dut.counter == 21'd0) begin
            calculate_expected();
            compare_maps();

            for (i = 0; i < 64; i = i + 1)
                expected_map[i] = next_expected[i];

            print_grid();
        end

        if (led_drive_signal) begin
            if ($realtime - last_high > 240 && $realtime < 1000000)
                //$display("Was low for %0.1f ns at %0.1f", $realtime - last_high - 125, $realtime);
            last_high = $realtime;
        end
    end

    initial begin
        $dumpfile("test/wave.vcd");
        $dumpvars(0, tb);

        rst_n = 0;
        rc_delay = 0;
        #4000;      // 4 us reset

        rst_n = 1;
        #6000;      // 6 us RC delay
        rc_delay = 1;

        #100000000;   // 100 ms
        $finish;
    end
endmodule