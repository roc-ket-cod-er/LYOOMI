# Designing my own ASIC! (99% Manually coded)

LYOOMI is an ASIC that has been designed, passed written tests, and will soon be tested on an FPGA and then put into production! It was designed in the spirit to learn, and therefore almost all of the code was made by hand. The little bit that was not, was understood thoroughly and then commented to ensure full comprehension.

## Design & Learning

I started this project on the 10th of November with zero knowledge of Verilog, and had only watched a few videos on ASICs and was hooked. Minor problem. **It was due on the 30th.** Of November. Just 20 days to design and test (in simulation). And I'm writing this on the 28th. Having a desgin that passes tests, and in simulation appears to do just as I desire.

![Image of my ASIC.](assets/image-2.png)

And so I start. In the beginning, having no knowledge of how to code in Verilog, I decided to ask the big gpt to help. I asked it to teach me how things work in Verilog. How to program in Verilog.

It helped me slowly build up enough knowledge to make what I have in `../src/project.v` and `../test/local_tb.v`. Of course, being a complete beginner at this language was super nice as it helped me make tonnes of mistakes every five seconds and have to go back the gpt to tell me what I screwed up.

![alt text](image.png)
![alt text](image-1.png)

But GPT itself wasn't being very helpful. It was hallucinating, a lot, probably just beacuse of me being on the free plan. And so, I switched to my paid Gemini plan, and that worked like a charm!

### Verilog learning: `<=`

Since Verilog is an HDL, a hardware description language, it's very different from most programming languages. Most notably, the use of `<=` and `=`. In a clocked loop (basically a loop that runs every clock) if you use `<=`, your instruction will take place at the end of the clock cycle, while `=` will be executed immediately. There was this one time where that would have been a super easy way to get it to work, but that's so against convention that I decided against it.

Instead, I had to use the following clunky syntax:

```verilog
wire [5:0] write_result;
assign write_result = write_bit(led_bit, counter[3:0]);
```

This pretty much does the same thing, using `wire` to declare a kind of variable pretty much, and then using `assign` to constantly drive `write_result` to the value of the current `write_bit()` function at the given `led_bit` and `counter[3:0]` value.

### Verliog learning: `reg var [3:0]` vs `reg [3:0] var`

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

### 