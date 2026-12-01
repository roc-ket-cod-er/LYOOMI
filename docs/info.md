## How it works

LYOOMI works by following the simple principals of Conway's Game of Life, starting from a pseudo-random state dependant upon the time differential between the `rst_n` pin going high and the `uo_out[0]` pin.

## How to test

To test, provide a 8 MHz clock to the clock line, and hold reset down during startup (I believe it needs to be held for at least a few µs after startup). From there have the `ui_in[0]` pin rise a time later. The amount of time this takes to rise will determine the starting state of the simulation.

## External hardware

Inputs: an RC Delay circuit is required on the `ui_in[0]` pin.
Outputs: A 16x16 grid of XL-0807RGBC-2812B RGB LEDs (from `uo_out[0]`).
