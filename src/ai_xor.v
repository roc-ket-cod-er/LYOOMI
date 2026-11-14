// Based off of or all AI code. Kind of like a sandbox

module xor_example (
    input wire a,
    input wire b,
    input wire clk,
    output wire [2:0] result
);

    reg [2:0] rng;
    
    always @(posedge clk) begin
        rng <= {rng[1:0], rng[2] ^ rng[1]};
    end

    assign result = rng;

endmodule