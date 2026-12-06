`default_nettype none

// square_wave_gen generates a square wave at 440Hz (A) which we use to test the DAC
// We use 2^14 as the amplitude, which is half of maximum at 16 bit resolution
// For the purposes of the experiment, we approximate 440Hz with 226800 system clock cycles of 100MHz

module square_wave_gen(
    input wire clk,
    input wire rst,

    output logic [15:0] pcm_out
);

    localparam PERIOD = 226800;
    localparam HALF_PERIOD = 113400;

    logic [31:0] counter;

    always_ff @(posedge clk) begin
        if (rst) begin
            counter <= 0;
        end else begin
            if (counter == PERIOD - 1)
                counter <= 0;
            else
                counter <= counter + 1;
        end
    end

    always_comb begin
        if (counter < HALF_PERIOD)
            pcm_out = 16'h4000; // 2^14
        else
            pcm_out = 16'hC000; // -2^14
    end

endmodule

`default_nettype wire