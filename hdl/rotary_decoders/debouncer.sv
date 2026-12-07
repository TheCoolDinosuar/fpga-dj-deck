`default_nettype none


module  debouncer #(
    parameter CLK_PERIOD_NS = 10,
    parameter DEBOUNCE_TIME_US = 5
    )( 
    input wire clk,
    input wire rst,
    input wire [1:0] dirty,
    output logic [1:0] clean);

    //exp cast to int since in Vivado $ceil keeps it as a real, aka float.
    localparam DEBOUNCE_CYCLES = int'($ceil(DEBOUNCE_TIME_US*1_000/CLK_PERIOD_NS));
    localparam COUNTER_SIZE = $clog2(DEBOUNCE_CYCLES);
    //alternatively:
    //localparam integer DEBOUNCE_CYCLES = $ceil(DEBOUNCE_TIME_MS*1_000_000/CLK_PERIOD_NS);
    //localparam integer COUNTER_SIZE = $clog2(DEBOUNCE_CYCLES);

    logic [COUNTER_SIZE-1:0] counter;
    logic [1:0] old_dirty;

    always_ff @(posedge clk)begin
        old_dirty <= dirty;
        if (rst)begin
            counter <= 0;
            clean <= dirty;
        end else begin
            if ( dirty != old_dirty)begin
                counter <= 0;
            end else if ( counter < DEBOUNCE_CYCLES)begin
                counter <= counter + 1;
            end else begin
                clean <= dirty;
            end
        end
    end
endmodule


`default_nettype wire
