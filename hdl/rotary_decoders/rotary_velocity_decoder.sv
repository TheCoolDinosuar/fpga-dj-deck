`default_nettype none
module rotary_decoder_velocity #(
    parameter MAX_VAL = 1024
)(
  input wire clk,
  input wire rst,

  input wire a,
  input wire b,

  output logic [31:0] counter,
  output logic [31:0] velocity
);
    logic [31:0] perCycle;
    logic [31:0] vels;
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
            perCycle <= 0;
            velocity <= 0;
            counter <= 0;
            syncA <= a;
            syncB<= b;
            sync2A <= a;
            sync2B <= b;
            prevA <= sync2A;
            prevB <= sync2B;
        end else begin
            perCycle <= perCycle + 1;
            syncA <= a;
            syncB <= b;

            sync2A <= syncA;
            sync2B <= syncB;

            prevA <= sync2A;
            prevB <= sync2B;
            case ({sync2A, sync2B, prevA, prevB})
                4'b1101, 4'b1011, 4'b0010, 4'b0100: begin
                    counter <= (counter == 0) ? 0 : counter - 1;
                    vels <= vels + 1;
                end         
                4'b1110, 4'b0111, 4'b0001, 4'b1000: begin 
                    counter <= (counter == MAX_VAL) ? counter : counter + 1;
                    vels <= vels + 1;
                end
                default: counter <= counter;
            endcase

            if (perCycle == MAX_VAL) begin
                vels <= 0;
                velocity <= vels;
                perCycle <= 0;
            end
        end
    end

endmodule