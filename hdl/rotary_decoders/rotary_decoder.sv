`default_nettype none
module rotary_decoder #(
    parameter MAX_VAL = 128
)(
  input wire clk,
  input wire rst,

  input wire a,
  input wire b,

  output logic [31:0] counter
);

    logic prevA;
    logic prevB;


    always_ff @(posedge clk ) begin
        if (rst) begin
            counter <= 0;
            prevA <= 1;
            prevB <= 0;
        end else begin
            prevA <= a;
            prevB <= b;
            if ((prevA & prevB & a & ~b) | (prevA & ~prevB & ~a & ~b) | (~prevA & ~prevB & ~a & b) | (~prevA & prevB & a & b)) begin
                counter <= (counter == 0) ? 0 : counter - 1;
                
                
            end else if ((a & b & prevA & ~prevB) | (a & ~b & ~prevA & ~prevB) | (~a & ~b & ~prevA & prevB) | (~a & b & prevA & prevB)) begin
                counter <= (counter == MAX_VAL) ? counter : counter + 1;
            end
        end
    end

endmodule