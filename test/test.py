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

    assert int(dut.uo_out.value) == 0

    # play_speed = 2'b11 (bits [5:4]), play = 1 (bit 1), rc_delay = 1 (bit 0) -> 0x33
    dut.ui_in.value = 0x33

    saw_high = False
    saw_low_after_high = False

    for _ in range(85_000):
        # Emulate open-drain pull-up on uio_in[0] (~uio_oe[0])
        try:
            oe0 = int(dut.uio_oe.value) & 1
        except ValueError:
            oe0 = 1
        dut.uio_in.value = 1 - oe0

        await ClockCycles(dut.clk, 1)
        try:
            led_out = int(dut.uo_out.value) & 1
        except ValueError:
            continue

        if led_out == 1:
            saw_high = True
        elif saw_high and led_out == 0:
            saw_low_after_high = True
            break

    assert saw_high, "uo_out[0] never went high"
    assert saw_low_after_high, "uo_out[0] never pulsed back low"
