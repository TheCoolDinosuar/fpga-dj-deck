`default_nettype none

module top_level(
    input wire              clk_100mhz, //100 MHz onboard clock
    input wire [15:0] sw,
    input wire [3:0] btn,

    //USE PMOD for rotary decoders (rename in top_level.xdc)
    input wire turn_A,
    input wire turn_B,
    input wire low_A,
    input wire low_B,
    input wire mid_A,
    input wire mid_B,
    input wire high_A,
    input wire high_B,


    output logic [15:0] led,
    output logic [2:0] rgb0,
    output logic [2:0] rgb1,

    output logic sd_clk,
    output logic sd_copi, 
    input wire sd_cipo,
    output logic sd_cs,
    input wire sd_cd_in
    );

    assign rgb0 = 0;
    assign rgb1 = 0;
 
    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    assign led[0] = sd_cd_in;
    assign led[1] = 1;



    // BASED ON THE Pointer logic of SD (size of addresses, increment tracj1offSet accordingly)
    logic signed [31:0] track1offSet;
    logic [31:0] track1Pointer;
    logic [31:0] speed;

    rotary_velocity_decoder #(
        .NUM_CYCLES(20) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) track1Rotary(
        .clk(clk),
        .rst(rst),
        .a(turn_A),
        .b(turn_B),
        .counter(track1offSet)
        .velocity(speed)
    )

    logic [31:0] final_address
    assign final_address_Track1 = track1offSet + track1Pointer // TODO shift track1offset

    logic ready;
    
    //Only increment the main pointer when a ready signal is passed back from SD
    always_ff begin
        if (rst) begin
            track1Pointer <= 0 // TODO based on where the track lies in ememory
        end else begin
            if (ready) begin
                track1Pointer <= track1Pointer + 1 //TODO plus however big the address is
            end
        end
    end

    sd SD_DATA(
        //TODO fill in later
        .ready(ready)
        .pointer1(final_address_Track1)
        //...
        //...
    )


    // compute a







endmodule // top_level

`default_nettype wire