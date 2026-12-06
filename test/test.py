import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

@cocotb.test()
async def test_project(dut):
    clock = Clock(dut.clk, 125, units="ns")  # 8 MHz
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 10)

    assert int(dut.uo_out.value) == 0               # Checks that all the outputs are zero to begin with

    dut.ui_in.value = 3     # Rising edge on rightmost two pins (3 -> b11 -> b00000011) (rc_delay and play)

    saw_high = False
    saw_low_after_high = False

    # This code basically just checks if the output line pulses high and then back low within 10 000 µs (80 000) clock cycles #
    for _ in range(80_000):
        await ClockCycles(dut.clk, 1)
        try:
            led_out = int(dut.uo_out.value) & 1         # `&1` is the opposite as last time, so we are only checking for whether the LED output is positive.
        except ValueError:
            continue
        if led_out == 1:
            # this code checks if it ever goes high
            saw_high = True
        elif saw_high and led_out == 0:
            saw_low_after_high = True
            break

    assert saw_high, "uo_out[0] never went high"
    assert saw_low_after_high, "uo_out[0] never pulsed back low"
