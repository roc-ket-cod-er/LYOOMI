import sys
import machine
from machine import Pin, PWM
import rp2
import time

# Run RP2040 at 128 MHz so 8 MHz PWM and 16 MHz PIO divide cleanly
machine.freq(128_000_000)

PIN_CLK   = 2   # GP2 -> FPGA clk_8mhz (Header Pin 3 / T2)
PIN_RST_N = 3   # GP3 -> FPGA rst_n    (Header Pin 5 / R2)
PIN_RC    = 4   # GP4 -> FPGA rc_delay (Header Pin 7 / R1)
PIN_LED   = 5   # GP5 <- FPGA led_out  (Header Pin 11 / R3)

# ANSI color codes for Thonny Shell (matching your new palette)
GREEN  = "\033[1;32m"  # Mint Emerald  (0xA80028)
BLUE   = "\033[1;34m"  # Sky Blue      (0x3800D8)
PURPLE = "\033[1;35m"  # Electric Purple (0x00A8B4)
DIM    = "\033[2;37m"  # Mid-fade / dimming transition
CYAN   = "\033[36m"
RESET  = "\033[0m"

# Exact settled colors (at dim_amount == 15 with brightness == 2'b00)
CELL_CHARS = {
    0xA80028: f"{GREEN}█{RESET}",   # Bright Mint Emerald (alive, 2 neighbors)
    0x3800D8: f"{BLUE}█{RESET}",    # Electric Sky Blue   (newborn, 3 neighbors)
    0x00A8B4: f"{PURPLE}█{RESET}",  # Electric Purple     (alive, 3 neighbors)
    0x000000: ".",                  # Off                 (dead)
}

# Set to True to print only the final settled frame of each generation (recommended),
# or False to print all 16 cross-fade sub-frames per generation.
SETTLED_ONLY = True

# PIO state machine: samples each WS2812B bit 500 ns after rising edge
@rp2.asm_pio(
    in_shiftdir=rp2.PIO.SHIFT_LEFT,
    autopush=True,
    push_thresh=24,
    fifo_join=rp2.PIO.JOIN_RX,
)
def ws2812_sniffer():
    wait(1, pin, 0) [7]   # Wait for rising edge + 8 cycles (500 ns)
    in_(pins, 1)          # 0-bit (375 ns high) reads 0; 1-bit (1000 ns high) reads 1
    wait(0, pin, 0)       # Wait for pulse to go low before next bit

# 1. Initialize pins before starting the 8 MHz clock
led_in  = Pin(PIN_LED, Pin.IN)
rst_n   = Pin(PIN_RST_N, Pin.OUT, value=0)
rc      = Pin(PIN_RC, Pin.OUT, value=0)
clk_pwm = PWM(Pin(PIN_CLK), freq=8_000_000, duty_u16=32768)

# 2. Start PIO sniffer at 16 MHz (62.5 ns per cycle)
sm = rp2.StateMachine(0, ws2812_sniffer, freq=16_000_000, in_base=led_in)
sm.active(1)

# 3. Release reset, let LFSR spin briefly, then trigger rising edge on rc_delay
time.sleep_ms(10)
rst_n.value(1)
time.sleep_ms(50)
rc.value(1)

while sm.rx_fifo() > 0:
    sm.get()

def format_pixel(val):
    if val in CELL_CHARS:
        return CELL_CHARS[val]
    # Any non-black value not in CELL_CHARS is mid-crossfade/dimming
    return f"{DIM}▒{RESET}"

def print_grid(pixels, gen, sub):
    rows = "\n".join(
        " ".join(format_pixel(pixels[y * 16 + x]) for x in range(16))
        for y in range(16)
    )
    label = f"Generation {gen}" if SETTLED_ONLY else f"Generation {gen} (fade {sub}/15)"
    sys.stdout.write(f"\n{CYAN}--- {label} ---{RESET}\n{rows}\n")

frame = []
last_rx = time.ticks_us()
gen = 1
subframe = 0

while True:
    while sm.rx_fifo() > 0:
        frame.append(sm.get() & 0xFFFFFF)
        last_rx = time.ticks_us()

    # >50 us idle gap marks the end of a 256-LED WS2812B frame
    if frame and time.ticks_diff(time.ticks_us(), last_rx) > 500:
        if len(frame) == 256:
            if not SETTLED_ONLY or subframe == 15:
                print_grid(frame, gen, subframe)

            subframe += 1
            if subframe == 16:
                subframe = 0
                gen += 1
        frame.clear()
