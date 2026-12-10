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
    input wire mid_A,
    input wire mid_B,
    input wire high_A,
    input wire high_B,
    input wire speed1_A,
    input wire speed1_B,
    input wire speed2_A,
    input wire speed2_B,
    input wire track1_A,
    input wire track1_B,
    input wire track2_A,
    input wire track2_B,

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
      .val({highBand, midBand, track1Offset }),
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
    /////////////////// Assign Audio Controls /////////////////////

    logic [4:0] speed1;
    logic [4:0] speed2;
    logic [7:0] highBand;
    logic [7:0] midBand;
    logic [7:0] lowBand;
    logic [7:0] track1Weight;
    logic [7:0] track2Weight;

    logic signed [15:0] track1Offset;
    logic signed [15:0] track2Offset;

    logic turn1A;
    logic turn1B;

    logic turn2A;
    logic turn2B;

    always_ff @(posedge clk_100mhz) begin
        if (sw[1]) begin
            turn1A <= turn_A;
            turn1B <= turn_B;
        end else begin
            turn2A <= turn_A;
            turn2B <= turn_B;
        end
    end

    rotary_decoder #(
        .MAX_VAL(32767), // TODO determine th enubmer of cyclces to calculate speed appropriately
        .MIN_VAL(-32767)
    ) scratch1Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(turn1A),
        .b(turn1B),
        .counter(track1Offset)
    );

    rotary_decoder #(
        .MAX_VAL(32767), // TODO determine th enubmer of cyclces to calculate speed appropriately
        .MIN_VAL(-32767)
    ) scratch2Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(turn2A),
        .b(turn2B),
        .counter(track2Offset)
    );

    rotary_decoder #(
        .MAX_VAL(31) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) speed1Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(speed1_A),
        .b(speed1_B),
        .counter(speed1)
    );

    rotary_decoder #(
        .MAX_VAL(31) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) speed2Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(speed2_A),
        .b(speed2_B),
        .counter(speed2)
    );

    rotary_decoder #(
        .MAX_VAL(255) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) highRotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(high_A),
        .b(high_B),
        .counter(highBand)
    );

    rotary_decoder #(
        .MAX_VAL(255) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) midRotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(mid_A),
        .b(mid_B),
        .counter(midBand)
    );

    //TODO not enough rotary decoders for lowBand
    assign lowBand = 8'b11_111_111;

    rotary_decoder #(
        .MAX_VAL(255) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) Vol1Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(track1_A),
        .b(track1_B),
        .counter(track1Weight)
    );

    rotary_decoder #(
        .MAX_VAL(255) // TODO determine th enubmer of cyclces to calculate speed appropriately
    ) Vol2Rotary(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .a(track2_A),
        .b(track2_B),
        .counter(track2Weight)
    );

    /////////////////////// Assigning FIR Coeffecients ///////////////////
    logic signed [15:0] coef_dout1;
    logic [8:0] speed_dout1;
    logic signed [15:0] coef1 [62:0];
    logic [5:0] coefNum1;
    logic [3:0] wait_bram1;
    logic [11:0] coef_addr1;
    
    assign coef_addr1 = {speed1, coefNum1};

    logic signed [15:0] coef_dout2;
    logic [8:0] speed_dout2;
    logic signed [15:0] coef2 [62:0];
    logic [5:0] coefNum2;
    logic [3:0] wait_bram2;
    logic [11:0] coef_addr2;
    
    assign coef_addr2 = {speed2, coefNum2};


    always_ff @(posedge clk_100mhz ) begin
        if (sys_rst) begin
            coefNum1 <= 0;
            wait_bram1 <= 0;
            coefNum2 <= 0;
            wait_bram2 <= 0;
        end else begin
            
            if (wait_bram1 == 4) begin
                wait_bram1 <= 0;
                coef1[coefNum1] <= coef_dout1;
                if (coefNum1 == 62) begin
                    coefNum1 <= 0;
                end else begin
                    coefNum1 <= coefNum1 + 1;
                end
            end else begin
                wait_bram1 <= wait_bram1 + 1;
            end


            if (wait_bram2 == 4) begin
                wait_bram2 <= 0;
                coef2[coefNum2] <= coef_dout2;
                if (coefNum2 == 62) begin
                    coefNum2 <= 0;
                end else begin
                    coefNum2 <= coefNum2 + 1;
                end
            end else begin
                wait_bram2 <= wait_bram2 + 1;
            end
        end
    end

    localparam FIR_SETTINGS_FILE = "coefficients.mem";
    localparam RESAMPLING_SETTINGS_FILE = "ratios.mem";


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(16),
        .RAM_DEPTH(2048),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(FIR_SETTINGS_FILE)
    ) coef_register1
    (
        .addra(coef_addr1),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(coef_dout1)      // RAM output data, width determined from RAM_WIDTH
    );


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(9),
        .RAM_DEPTH(32),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(RESAMPLING_SETTINGS_FILE)
    ) speed_register1
    (
        .addra(speed1),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(speed_dout1)      // RAM output data, width determined from RAM_WIDTH
    );


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(16),
        .RAM_DEPTH(2048),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(FIR_SETTINGS_FILE)
    ) coef_register2
    (
        .addra(coef_addr2),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(coef_dout2)      // RAM output data, width determined from RAM_WIDTH
    );


    xilinx_single_port_ram_read_first
    #(
        .RAM_WIDTH(9),
        .RAM_DEPTH(32),
        .RAM_PERFORMANCE("HIGH_PERFORMANCE"),
        .INIT_FILE(RESAMPLING_SETTINGS_FILE)
    ) speed_register2
    (
        .addra(speed2),     // Address bus, width determined from RAM_DEPTH
        .dina(16'b0),          // RAM input data, width determined from RAM_WIDTH
        .clka(clk_100mhz),     // Clock
        .wea(1'b0),            // Write enable
        .ena(1'b1),            // RAM Enable, for additional power savings, disable port when not in use
        .rsta(sys_rst), // Output reset (does not affect memory contents)
        .regcea(1'b1),         // Output register enable
        .douta(speed_dout2)      // RAM output data, width determined from RAM_WIDTH
    );



    logic signed [15:0] processedAudio;
    logic audio_process_ready1;
    logic audio_process_ready2;
    logic signed [15:0] signed_pcm1;
    logic signed [15:0] signed_pcm2;

    assign signed_pcm1 = $signed(song1_pcm);
    assign signed_pcm2 = $signed(song2_pcm);

    //Audio Pipeline

    twoTrack two_track_pipe (
        .clk(clk_100mhz),
        .rst(sys_rst),

        .data_valid_in1(1'b1),
        .pcm_data1(signed_pcm1),

        .data_valid_in2(1'b1),
        .pcm_data2(signed_pcm2),

        .data_read_forward(i2s_ready),

        .factors1(coef1),
        .speed_up1(speed_dout1[4:0]),
        .slow_down1(speed_dout1[8:5]),
        .factors2(coef2),
        .speed_up2(speed_dout2[4:0]),
        .slow_down2(speed_dout2[8:5]),

        .lowScale1(lowBand),
        .midScale1(midBand),
        .highScale1(highBand),
        .lowScale2(lowBand),
        .midScale2(midBand),
        .highScale2(highBand),
        
        .echo1(sw[10]),
        .echo2(sw[10]),

        .track1Weight(track1Weight),
        .track2Weight(track2Weight),

        .pcm_out(processedAudio),
        .data_valid_out(),
        .data_read_backward1(audio_process_ready1),
        .data_read_backward2(audio_process_ready2)
    );



    

    // We use two buffers here to enable seamless playback between memory blocks
    // of the SD card.
    // The SD controller will alternate between writing between pcm_buf1 and
    // pcm_buf2, and the I2S controller will alternate between them as well. 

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
        .audio_processing_ready(audio_process_ready1),
        .scratch_offset(track1Offset<<< 6),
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
        .audio_processing_ready(audio_process_ready2),
        .scratch_offset(track2Offset<<< 6),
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