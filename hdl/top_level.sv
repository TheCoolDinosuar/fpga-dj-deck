`default_nettype none

// Demonstrate functional I2S controller + DAC pipeline.
// We generate a 440Hz square wave and feed it through the I2S controller to the DAC.

module top_level(
    input wire clk_100mhz,
    input wire [15:0] sw,
    input wire [3:0] btn,
    output logic [15:0] led,
    output logic [2:0] rgb0,
    output logic [2:0] rgb1,

    //USE PMOD for rotary decoders (rename in top_level.xdc)
    input wire turn_A,
    input wire turn_B,
    input wire low_A,
    input wire low_B,
    input wire mid_A,
    input wire mid_B,
    input wire high_A,
    input wire high_B,

    output logic sd_clk,
    output logic sd_copi, 
    input wire sd_cipo,
    output logic sd_cs,
    input wire sd_cd_in,

    output logic i2s_ws,
    output logic i2s_sd,
    output logic i2s_bclk,

    output logic [3:0] ss0_an,//anode control for upper four digits of seven-seg display
    output logic [3:0] ss1_an,//anode control for lower four digits of seven-seg display
    output logic [6:0] ss0_c, //cathode controls for the segments of upper four digits
    output logic [6:0] ss1_c //cathode controls for the segments of upper four digits
    );

    assign rgb0 = 0;
    assign rgb1 = 0;
 
    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    logic initialized;
    assign led[0] = !sd_cd_in; // sd_cd_in is active low

    logic in_powerup;
    logic in_cmd0;
    logic in_cmd8;
    logic in_cmd55;
    logic in_acmd41;
    logic in_ready;
    logic in_reading;
    logic in_receiving;
    assign led[1] = in_powerup;
    assign led[2] = in_cmd0;
    assign led[3] = in_cmd8;
    assign led[4] = in_cmd55;
    assign led[5] = in_acmd41;
    assign led[6] = in_ready;
    assign led[7] = in_reading;
    assign led[8] = in_receiving;
    logic [39:0] cmd8_response;

    logic [15:0] pcm_signal;

    square_wave_gen signal(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .pcm_out(pcm_signal)
    );

    i2s_controller i2s_con(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .sample(pcm_signal),
        .ready(),
        .bclk(i2s_bclk),
        .ws(i2s_ws),
        .sd(i2s_sd)
    );

    logic data_valid;
    logic sd_ready;
    logic write_trigger;
    logic [4095:0] block;

    logic [7:0] last_byte;

    sd_controller sd_con(
        .clk(clk_100mhz),
        .rst(sys_rst),

        .copi(sd_copi),
        .cipo(sd_cipo),
        .dclk(sd_clk),
        .cs(sd_cs),

        .address(0),
        .write_trigger(write_trigger),
        .data_out(block),
        .data_valid(data_valid),
        .ready(sd_ready),

        .in_powerup(in_powerup),
        .in_cmd0(in_cmd0),
        .in_cmd8(in_cmd8),
        .in_cmd55(in_cmd55),
        .in_acmd41(in_acmd41),
        .in_ready(in_ready),
        .in_reading(in_reading),
        .in_receiving(in_receiving),
        .cmd8_response(cmd8_response),
        .last_byte(last_byte)
    );

    logic [6:0] ss_c;
    assign ss0_c = ss_c;
    assign ss1_c = ss_c;

    seven_segment_controller mssc(
      .clk(clk_100mhz),
      .rst(sys_rst),
      .val(block[4095:4064]),
      .cat(ss_c),
      .an({ss0_an, ss1_an})
      );

    logic havent_read_yet;
    always_ff @(posedge clk_100mhz) begin
        if (sys_rst) begin
            havent_read_yet <= 1;
            write_trigger <= 0;
        end else begin
            write_trigger <= 0;
            if (sd_ready & havent_read_yet) begin
                write_trigger <= 1;
                havent_read_yet <= 0;
            end
        end
    end
    assign led[9] = !havent_read_yet;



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

    //sd SD_DATA(
        //TODO fill in later
        //.ready(ready)
        //.pointer1(final_address_Track1)
        //...
        //...
    //)


    // compute a

endmodule // top_level

`default_nettype wire