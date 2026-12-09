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
    // input wire turn_A,
    // input wire turn_B,
    // input wire low_A,
    // input wire low_B,
    // input wire mid_A,
    // input wire mid_B,
    // input wire high_A,
    // input wire high_B,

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
    output logic [6:0] ss1_c, //cathode controls for the segments of upper four digits
    output logic [5:0] pmodb
    );

    // Debugging peripherals

    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    assign rgb0 = 0;
    assign rgb1 = 0;
    assign led[0] = !sd_cd_in; // sd_cd_in is active low
    assign led[14:9] = sd_rd_addr[5:0];

    logic [6:0] ss_c;
    assign ss0_c = ss_c;
    assign ss1_c = ss_c;

    seven_segment_controller mssc(
      .clk(clk_100mhz),
      .rst(sys_rst),
      .val({16'h0000, song2_pcm}),
      .cat(ss_c),
      .an({ss0_an, ss1_an})
      );

    // SD Controller

    logic [7:0] sd_dout;
    logic sd_valid;
    logic sd_ready;
    logic sd_read_trigger;
    logic [31:0] sd_rd_addr;

    sd_controller sd_con(
        .clk(clk_100mhz),
        .rst(sys_rst),

        .copi(sd_copi),
        .cipo(sd_cipo),
        .dclk(sd_clk),
        .cs(sd_cs),

        .address(sd_rd_addr),
        .start_read(sd_read_trigger),
        .dout(sd_dout),
        .valid(sd_valid),
        .ready(sd_ready)
    );

    logic [4:0] speed;

    assign speed = sw[8:4];



    logic signed [15:0] coef_dout;
    logic [8:0] speed_dout;
    logic signed [15:0] coef [62:0];
    logic [5:0] coefNum;
    logic [3:0] wait_bram;
    logic [11:0] coef_addr;
    
    assign coef_addr = {speed, coefNum};

    always_ff @(posedge clk_100mhz ) begin
        if (sys_rst) begin
            coefNum <= 0;
            wait_bram <= 0;

        end else begin
            
            if (wait_bram == 4) begin
                wait_bram <= 0;
                coef[coefNum] <= coef_dout;
                if (coefNum == 62) begin
                    coefNum <= 0;
                end else begin
                    coefNum <= coefNum + 1;
                end
            end else begin
                wait_bram <= wait_bram + 1;
            end
        end
    end



    logic signed [15:0] processedAudio;
    logic audio_process_ready;
    logic signed [15:0] signed_pcm;
    assign signed_pcm = $signed(pcm_signal);
    logic [7:0] highBand;
    logic [7:0] midBand;
    logic [7:0] lowBand;

    assign highBand = {sw[14], sw[13], 6'b111_111};
    assign midBand = {sw[12], sw[11], 6'b111_111};
    assign lowBand = {sw[10], sw[9], 6'b111_111};

    //Audio Pipeline

    audioPipeline audio_pipeline (
        .clk(clk_100mhz),
        .rst(sys_rst),

        .data_valid_in(1'b1),
        .pcm_data(signed_pcm),
        .data_read_forward(i2s_ready),

        .factors(coef),
        .speed_up(speed_dout[4:0]),
        .slow_down(speed_dout[8:5]),

        .highScale(highBand),
        .midScale(midBand),
        .lowScale(lowBand),

        .echo(sw[2]),

        .pcm_out(processedAudio),
        .data_valid_out(),
        .data_read_backward(audio_process_ready)    
    );


    localparam FIR_SETTINGS_FILE = "coefficients.mem";
    localparam RESAMPLING_SETTINGS_FILE = "ratios.mem";


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(16),
        .RAM_DEPTH(2048),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(FIR_SETTINGS_FILE)
    ) coef_register
    (
        .addra(coef_addr),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(coef_dout)      // RAM output data, width determined from RAM_WIDTH
    );


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(9),
        .RAM_DEPTH(32),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(RESAMPLING_SETTINGS_FILE)
    ) speed_register
    (
        .addra(speed),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(speed_dout)      // RAM output data, width determined from RAM_WIDTH
    );

    // We use two buffers here to enable seamless playback between memory blocks
    // of the SD card.
    // The SD controller will alternate between writing between pcm_buf1 and
    // pcm_buf2, and the I2S controller will alternate between them as well. 

    pcm_buffer pcm_buf1(
    logic [15:0] song1_pcm;
    logic [31:0] sd_rd_addr1;
    logic sd_req1;
    logic sd_grant1;
    logic [7:0] sd_dout1;
    logic sd_valid1;
    logic [15:0] song2_pcm;
    logic [31:0] sd_rd_addr2;
    logic sd_req2;
    logic sd_grant2;
    logic [7:0] sd_dout2;
    logic sd_valid2;

    sd_arbiter arbiter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .song1_rd_addr(sd_rd_addr1),
        .song2_rd_addr(sd_rd_addr2),
        .song_addr(sd_rd_addr),
        .trigger(sd_read_trigger),
        .ready(sd_ready),
        .din(sd_dout),
        .valid(sd_valid),
        .sd_request1(sd_req1),
        .sd_request2(sd_req2),
        .sd_grant1(sd_grant1),
        .sd_grant2(sd_grant2),
        .dout1(sd_dout1),
        .dout2(sd_dout2),
        .valid1(sd_valid1),
        .valid2(sd_valid2)
    );

    song_controller song1_controller(
        .clk(clk_100mhz),
        .rst(sys_rst),

        .song_start_addr(32'd0),
        .song_end_addr(32'd33524),
        .audio_processing_ready(i2s_ready),
        .sd_request(sd_req1),
        .sd_grant(sd_grant1),
        .sd_valid(sd_valid1),
        .sd_dout(sd_dout1),
        .sd_rd_addr(sd_rd_addr1),

        .pcm_out(song1_pcm)
    );

    song_controller song2_controller(
        .clk(clk_100mhz),
        .rst(sys_rst),

        .song_start_addr(32'd33524),
        .song_end_addr(32'd60901),
        .audio_processing_ready(i2s_ready),
        .sd_request(sd_req2),
        .sd_grant(sd_grant2),
        .sd_valid(sd_valid2),
        .sd_dout(sd_dout2),
        .sd_rd_addr(sd_rd_addr2),

        .pcm_out(song2_pcm)
    );

    // switch between square_wave and song1
    logic [15:0] pcm_signal;
    logic [15:0] square_wave;
    assign pcm_signal = sw[15] ? $signed(square_wave) >>> 4 : ($signed(song1_pcm) >>> 1) + ($signed(song2_pcm) >>> 1);

    // I2S Controller

    square_wave_gen signal(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .pcm_out(square_wave)
    );

    logic i2s_ready;
    i2s_controller i2s_con(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .sample(processedAudio),
        .ready(i2s_ready),
        .bclk(i2s_bclk),
        .ws(i2s_ws),
        .sd(i2s_sd)
    );

endmodule // top_level

`default_nettype wire