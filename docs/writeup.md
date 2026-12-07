# Designing LYOOMI!

LYOOMI is an ASIC that has been designed, passed written tests, and will soon be tested on an FPGA and then put into production! It was designed in the spirit to learn, and therefore almost all of the code was made by hand. The little bit that was not, was understood thoroughly and then commented to ensure full comprehension.

It is a hardware representation of Conway's Game of Life, on an 16x16 toroidal grid. It has an input on `ui[0]` for an RC Delay Circuit, and an output at `uo[0]` for the communication to an 16x16 grid of WS2812B based LEDs.

## Design & Learning

I started this project on the 10th of November with zero knowledge of Verilog, and had only watched a few videos on ASICs and was hooked. Minor problem. **It was due on the 30th.** Of November. Just 20 days to design and test (in simulation). And I'm writing this on the 28th. Having a design that passes tests, and in simulation appears to do just as I desire.

![Image of my ASIC.](assets/image-2.png)

And so I start. In the beginning, having no knowledge of how to code in Verilog, I decided to ask the big gpt to help. I asked it to teach me how things work in Verilog. How to program in Verilog.

It helped me slowly build up enough knowledge to make what I have in `../src/tt_um_GOL.v` and `../test/local_tb.v`. Of course, being a complete beginner at this language was super nice as it helped me make tonnes of mistakes every five seconds and have to go back the gpt to tell me what I screwed up.

![gpt](assets/image.png)
![gpt](assets/image-1.png)

But GPT itself wasn't being very helpful. It was hallucinating, a lot, probably just beacuse of me being on the free plan. And so, I switched to my paid Gemini plan, and that worked like a charm!

### Verilog: `<=` vs `=`

Since Verilog is an HDL, a hardware description language, it's very different from most programming languages. Most notably, the use of `<=` and `=`. In a clocked loop (basically a loop that runs every clock) if you use `<=`, your instruction will take place at the end of the clock cycle, while `=` will be executed immediately. There was this one time where that would have been a super easy way to get it to work, but that's so against convention that I decided against it.

`=` is used for sequential logic. Do this, then this, then that. On the other hand,  `<=` is used for combinational logic, do everything at the end of the clock cycle, togeather.

Instead, I had to use the following clunky syntax:

```verilog
wire [5:0] write_result;
assign write_result = write_bit(led_bit, counter[3:0]);
```

This pretty much does the same thing, using `wire` to declare a kind of variable pretty much, and then using `assign` to constantly drive `write_result` to the value of the current `write_bit()` function at the given `led_bit` and `counter[3:0]` value.

### Verilog: `reg var [3:0]` vs `reg [3:0] var`

This was something that really though me off, but you'll pretty much exclusively use the second one, which pretty much declares a variable that's 4 bits (yes it's inclusive).

The left side declares an array of 4x 1-bit variables, which means you can't add it and other convenient stuff:

```verilog
reg v1 [3:0];
reg v2 [3:0];

reg [3:0] r1;
reg [3:0] r2;
```

If we have the above declaration, we can do the following:

```verilog
output_reg = r1 + r2;
```

but not:

```verilog
output_reg = v1 + v2;
```

Thanks to the fact that one is defined as an array of registers, while the other is defined as just a register. Real use cases for me include the following:

```verilog
reg game_map [63:0];
reg modi_map [63:0];

reg [15:0] rng;				// ...
reg [05:0] cell_index;		// ...
```

The first may eventually become an array of arrays, holding the different states that different cells are in, while the second is just how you define a big number or whatever other register you can think of.

### Verilog: Clocks

This should be a quick one, but something that took a bit of getting used to is that everything needs to be clocked, meaning that you have a bunch of different things your chip might want to do, but you have to tell it to only do one (or a few) things in one clock cycle and then wait for the next one. Furthermore it needs to remember throughout clocks what it was working on last time and stuff. That's why I have the above `cell_index` variable, it holds onto the cell's identifier while we edit or display it.

Furthermore, for more complicated setups, you may need an FSM, a finite state machine, which basically is a fancy way of calling a register that's job is to change and then in the next clock cycle tell the chip what part of its circuity needs to be running. My chip has the follwing states:

```verilog
reg [2:0] state;			// Allow there to be many states

localparam SRST    = 3'b000;
localparam SINIT   = 3'b001;
localparam SRUN    = 3'b010;
localparam SCOPY   = 3'b011;
localparam SCHECK  = 3'b100;
localparam SDECIDE = 3'b101;
localparam SWRITE  = 3'b110;
localparam SWAIT   = 3'b111;
```

This is because the chip may be reseting, intializing, preping for the next run (SRUN), copying the values from the modified game map to the official one, writing to the LEDs, waiting for the LEDs to recieve the reset, or checking/deciding if the cell lives. Note that SRST is not used and is just there for the funsies and so that GTKWave doesn't give me a big red bar for the entire time that the state is undefined.

### GTKWave

The tool that we use to analyze the outputs from the chip is called GTKWave, and it is really handy when debugging why something isn't giving the right values. For me it was mostly used to inspect that the chip was sending 0s and 1s to the LEDs and that the RNG (random number generator) was working.

![GTK Wave](assets/image-3.png)

Top is the clock, bottom is the signal output from the chip.

## RNG

The RNG probably took the most amount of time to implement as getting real entropy is really really really hard. Originally I wanted to work with a ring oscilator, that's basically just a bunch of not gates that, because they are shorted, just flip on/off really really quickly and at a unpredictable rate.

This would permit my chip to seed itself with something relatively random, and then use the LFSR on its own to then cycle the bits in a pseudo-random way.

However, there could easily be the problem of the synthesizer optimising away the not gates, so I settled on using an external RC delay circuit, and thanks to the 8 MHz clock (125ns period) If there's just a deviation of 0.1ms to high (as in it takes just 100 µs more/less for the RC delay to go high) then it will complete 800 full cycles, enough to get an insanely different number. All it really needs is a variation of a maybe 10 cycles, thanks to the way that LFSRs work.

### LFSR

So wait: how *do* LFSRs work? LFSRs function by the shifting around of bits in a way that guarantees to go through all other values (except for 0). They're just a fancy operation, and for the 16 bit LFSR on LYOOMI, it looks like the following:

```verilog
/* Update the LFSR RNG */
rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};
```

Basically, it will eliminate the most significant bit and then left shift all the existing bits. The new place will then be filled with the XOR of the 15th, 13th, 12th and 10th bits (from 0).

It is very important to note that LFSRs will get stuck at zero, and thus I reset mine to `rng <= 16'h0A0A;`, you can do as you please but just make sure that it's never zero.

### Entropy

As stated above, the source of entropy for my RNG is just the simple variation between the time required to reset and the time that it takes for the RC delay circuit to go high.

## Real World Testing

So, I hooked up my raspberry pi pico to act as the LEDs, and ran the simulation on my IcePi FPGA!!! It was so fun to watch I've been staring at this for hours and hours and its just so freaking fun to stare at!!!

![Screenshot of it running](assets/image-6.png)

## Debugging

And right as I said that everything looked ok ...

I was analyzing the wave form to see what the LED outputs looked like, and for some reason they still looked like the older version, where alive was full white and dead was full black.

![full white](assets/image-4.png)

You can see that instead of a 1 being sent once every 24 bits as my code should be, its being sent all 24 out of 24 when the LEDs are on.

---

Ok next thing: I spent so freaking long wondering why it wouldn't display the correct colors, and that just turned out to be because I was looking at the wrong wave form. I had moved files around, and I thought `test/local_tb.v`'s target file of `wave.vcd` would be relative to the file, but nope it was relative to the directory in which I ran the building command, so it made a root level `wave.vcd` and I was looking at `test/wave.vcd`... burnt an hour and a half on this :(

![waveforms working properly](assets/image-5.png)

You can see, above, that the waveform successfully shows only one high bit, and most are low, to signal that only the one green bit is going high! While inspecting these waveforms I noticed that in the 0 pulses, it wouldn't go high for enough time, and would go low for too much time, so I fixed that as well.