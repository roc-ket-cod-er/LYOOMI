// Based off of or all AI code. Kind of like a sandbox

module xor_example (
    input wire st,
    input wire clk,
    output wire [2:0] result
);

    reg [2:0] rng;
    
    always @(posedge clk) begin
        if (st) begin
            rng = 3'b101;
        end
        rng <= {rng[1:0], rng[2] ^ rng[1]};
    end

    assign result = rng;

endmodule