`default_nettype none

// Demonstrate functional I2S controller + DAC pipeline.
// We generate a 440Hz square wave and feed it through the I2S controller to the DAC.

module top_level(
    input wire [15:0] sw,
    input wire [3:0] btn,
    input wire clk_100mhz,
    output logic [15:0] led,
    output logic [2:0] rgb0,
    output logic [2:0] rgb1,

    output logic sd_clk,
    output logic sd_copi, 
    input wire sd_cipo,
    output logic sd_cs,
    input wire sd_cd_in,

    output logic i2s_ws,
    output logic i2s_sd,
    output logic i2s_bclk
    );

    assign rgb0 = 0;
    assign rgb1 = 0;
 
    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    assign led[0] = sd_cd_in;
    assign led[1] = 1;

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

endmodule // top_level

`default_nettype wire