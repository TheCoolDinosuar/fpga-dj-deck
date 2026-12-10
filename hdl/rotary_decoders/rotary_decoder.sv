`default_nettype none
module rotary_decoder #(
    parameter MAX_VAL = 1024,
    parameter MIN_VAL = 0,
    parameter RESET_VALUE = 0
)(
  input wire clk,
  input wire rst,

  input wire a,
  input wire b,

  output logic signed [31:0] counter
);

    logic prevA;
    logic prevB;

    //logic debouncedA;
    //logic debouncedB;

    /*debouncer #(
        .CLK_PERIOD_NS(10),
        .DEBOUNCE_TIME_US(10)
    ) debouncingAB (
        .clk(clk),
        .rst(rst),
        .dirty({a,b}),
        .clean({debouncedA,debouncedB})
    ); */

    logic syncA;
    logic syncB;

    logic sync2A;
    logic sync2B;

    always_ff @(posedge clk ) begin
        if (rst) begin
            counter <= RESET_VALUE;
            syncA <= a;
            syncB<= b;
            sync2A <= a;
            sync2B <= b;
            prevA <= sync2A;
            prevB <= sync2B;
        end else begin
            syncA <= a;
            syncB <= b;

            sync2A <= syncA;
            sync2B <= syncB;

            prevA <= sync2A;
            prevB <= sync2B;
            case ({sync2A, sync2B, prevA, prevB})
                4'b1101, 4'b1011, 4'b0010, 4'b0100: counter <= (counter == MIN_VAL) ? 0 : counter - 1;
                4'b1110, 4'b0111, 4'b0001, 4'b1000: counter <= (counter == MAX_VAL) ? counter : counter + 1;
                default: counter <= counter;
            endcase
        end
    end

endmodule