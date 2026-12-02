/* local_tb.v */

/* run using `iverilog -o test/simulation.vvp src/project.v test/local_tb.v ; vvp test/simulation.vvp ; gtkwave test/wave.vcd` */

/* LEDs are XL-0807RGBC-2812B-S */

`timescale 1ns/1ps

module tb;
    realtime last_high;

    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] ui_in = 0;
    reg [7:0] uio_in = 0;

    reg rc_delay = 0;
    reg play = 0;

    wire [7:0] upper_result;
    wire [7:0] lower_result;
    wire [7:0] oe;

    wire led_drive_signal;

    reg expected_map [255:0];
    reg next_expected [255:0];
    reg reference_ready = 0;

    integer x, y;
    integer nx, ny;
    integer count;
    integer i;
    integer errors;

    // Override WAIT_CYCLES for fast simulation (312.5 us wait between frames)
    tt_um_GOL #(
        .WAIT_CYCLES(24'd2500)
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

    always @(*) begin
        ui_in[0] = rc_delay;
        ui_in[1] = play;
    end

    assign led_drive_signal = lower_result[0];

    task print_grid;
        integer px, py;
        begin
            for (py = 0; py < 16; py = py + 1) begin
                for (px = 0; px < 16; px = px + 1) begin
                    if (dut.game_map[px + py*16] === dut.nei2)
                        $write("G ");
                    else if (dut.game_map[px + py*16] === dut.nei3)
                        $write("R ");
                    else if (dut.game_map[px + py*16] === dut.newb)
                        $write("B ");
                    else if (dut.game_map[px + py*16] === dut.dead)
                        $write(". ");
                    else if (dut.game_map[px + py*16] === dut.jded)
                        $write("* ");
                    else
                        $write("X ");
                end
                $display("");
            end
            $display("");
        end
    endtask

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
                $display("PASS: All 256 cells match!");
            else
                $display("FAIL: %0d mismatches!", errors);
        end
    endtask

    always @(negedge clk) begin
        // Reset reference tracking if the board re-initializes due to stagnation
        if (dut.state == 3'b000) begin
            reference_ready = 0;
        end
        // Capture initial grid right after SINIT finishes cell 255 and enters SCHECK (3'b001)
        else if (!reference_ready && dut.state == 3'b001 && dut.cell_index == 8'd0 && dut.check == 3'd0) begin
            for (i = 0; i < 256; i = i + 1)
                expected_map[i] = (dut.game_map[i] != dut.dead);

            reference_ready = 1;
            $display("Initial 16x16 reference grid captured:");
            print_grid();
        end
        // Check right after SDECIDE finishes cell 255 and transitions into SWRITE (3'b011) at cell 0
        else if (reference_ready && dut.state == 3'b011 && dut.cell_index == 8'd0 && dut.counter == 24'd0) begin
            calculate_expected();
            compare_maps();

            for (i = 0; i < 256; i = i + 1)
                expected_map[i] = next_expected[i];

            print_grid();
        end
    end

    initial begin
        $dumpfile("test/wave.vcd");
        $dumpvars(0, tb);

        rst_n = 0;
        rc_delay = 0;
        play = 1;
        #4000;      // 4 us reset

        rst_n = 1;
        #6000;      // 6 us RC delay
        rc_delay = 1;

        #100000000; // 100 ms
        $finish;
    end
endmodule