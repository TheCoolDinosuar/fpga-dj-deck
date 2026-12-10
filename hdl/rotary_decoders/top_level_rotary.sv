`default_nettype none

module top_level_rotary(
    input wire              clk_100mhz, //100 MHz onboard clock
    input wire [15:0] sw,
    input wire [3:0] btn,

    //USE PMOD for rotary decoders (rename in top_level.xdc)
    input wire turn_A,
    input wire turn_B,
    /*input wire low_A,
    input wire low_B,
    input wire mid_A,
    input wire mid_B,
    input wire high_A,
    input wire high_B, */


    output logic [15:0] led,
    output logic [2:0] rgb0,
    output logic [2:0] rgb1,

    output logic [3:0] ss0_an,//anode control for upper four digits of seven-seg display
    output logic [3:0] ss1_an,//anode control for lower four digits of seven-seg display


    output logic [6:0] ss0_c, //cathode controls for the segments of upper four digits
    output logic [6:0] ss1_c //cathode controls for the segments of lower four digits
    );

    assign rgb0 = 0;
    assign rgb1 = 0;
 
    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    assign led[1] = 1;
    assign led[2] = turn_A;
    assign led[3] = turn_B;



    // BASED ON THE Pointer logic of SD (size of addresses, increment tracj1offSet accordingly)
    logic signed [31:0] val;
    logic [31:0] velocity;

    rotary_decoder_velocity #(
        .MAX_VAL(2267) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) track1Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(turn_A),
        .b(turn_B),
        .counter(val),
        .velocity(velocity)
    );

    // compute a
    logic [6:0] ss_c; //used to grab output cathode signal for 7s leds

    seven_segment_controller mssc(
      .clk(clk_100mhz),
      .rst(sys_rst),
      .val({velocity[15:0], val[15:0]}),
      .cat(ss_c),
      .an({ss0_an, ss1_an})
      );
    

    assign ss0_c = ss_c; //control upper four digit's cathodes!
    assign ss1_c = ss_c; //same as above but for lower four digits!







endmodule // top_level

`default_nettype wire