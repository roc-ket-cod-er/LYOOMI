# LYOOMI

LYOOMI is an ASIC that has been designed, passed written tests, and will soon be tested on an FPGA and then put into production! It was designed in the spirit to learn, and therefore almost all of the code was made by hand. The little bit that was not, was understood thoroughly and then commented to ensure full comprehension.

It is a hardware representation of Conway's Game of Life, on an 16x16 toroidal grid. It has an input on `ui[0]` for an RC Delay Circuit, and an output at `uo[0]` for the communication to an 16x16 grid of WS2812B based LEDs.

Here's an image of the synthesization!
![Image of my ASIC.](docs/assets/image-2.png)