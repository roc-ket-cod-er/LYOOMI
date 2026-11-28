<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

LYOOMI works by following the simple principals of Conway's Game of Life, starting from a pseudo-random state dependant upon the time differential between the `rst_n` pin going high and the `uo_out[0]` pin.

## How to test

To test, provide a 8 MHz clock to the clock line, and hold reset down during startup (I believe it needs to be held for at least a few µs after startup). From there have the `uo_out[0]` pin rise a time later. The amount of time this takes to rise will determine the starting state of the simulation.

## External hardware

Inputs: an RC Delay circuit is required on the `ui_in[0]` pin.
Outputs: A 8x8 grid of XL-0807RGBC-2812B RGB LEDs (from `uo_out[0]`).
