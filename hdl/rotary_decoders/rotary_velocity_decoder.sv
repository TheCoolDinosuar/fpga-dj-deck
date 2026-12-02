`default_nettype none
module rotary_velocity_decoder #(
    parameter NUM_CYCLES = 4096
)(
  input wire clk,
  input wire rst,

  input wire a,
  input wire b,

  output logic signed [31:0] counter,
  output logic [31:0] velocity
);

    logic prevA;
    logic prevB;

    logic [31:0] counts;
    logic [31:0] clk2;


    always_ff @(posedge clk ) begin
        if (rst) begin
            counter <= 0;
            prevA <= 1;
            prevB <= 0;
            counts <= 0;
            clk2 <= 0;
        end else begin

            prevA <= a;
            prevB <= b;

            if (clk2 == NUM_CYCLES - 1) begin
                clk2 <= 0;
                velocity <= counts;
                counts <= 0;
            end else begin
                clk2 <= clk2 + 1;
            end

            if ((prevA & prevB & a & ~b) | (prevA & ~prevB & ~a & ~b) | (~prevA & ~prevB & ~a & b) | (~prevA & prevB & a & b)) begin
                counter <= counter - 1;
                counts <= counts + 1;
                
                
            end else if ((a & b & prevA & ~prevB) | (a & ~b & ~prevA & ~prevB) | (~a & ~b & ~prevA & prevB) | (~a & b & prevA & prevB)) begin
                counter <= counter + 1;
                counts <= counts + 1;
            end
        end
    end

endmodule