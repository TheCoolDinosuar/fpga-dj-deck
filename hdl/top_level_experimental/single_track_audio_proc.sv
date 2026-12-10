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

    assign rgb0 = 0;
    assign rgb1 = 0;
 
    //have btnd control system reset
    logic sys_rst;
    assign sys_rst = btn[0];

    logic initialized;
    assign led[0] = !sd_cd_in; // sd_cd_in is active low
    logic [15:0] pcm_signal;
    logic [15:0] square_wave;
    logic [15:0] sd_signal;

    logic in_powerup;
    logic in_cmd0;
    logic in_cmd8;
    logic in_cmd55;
    logic in_acmd41;
    logic in_ready;
    logic in_reading;
    logic in_receiving;
    logic [31:0] read_latency;
    assign led[1] = in_powerup;
    assign led[2] = in_cmd0;
    assign led[3] = in_cmd8;
    assign led[4] = in_cmd55;
    assign led[5] = in_acmd41;
    assign led[6] = in_ready;
    assign led[7] = in_reading;
    assign led[8] = in_receiving;
    assign led[14:9] = sd_rd_addr[5:0];
    assign led[15] = buffer_loaded;
    assign pmodb[3:0] = sd_byte_out;
    assign pmodb [4] = sd_data_valid;
    assign pmodb[5] = write_trigger;
    logic [39:0] cmd8_response;

    logic sd_data_valid;
    logic sd_ready;
    logic write_trigger;
    logic [7:0] sd_byte_out;
    logic [9:0] sd_byte_counter;

    // SD Controller

    sd_controller sd_con(
        .clk(clk_100mhz),
        .rst(sys_rst),

        .copi(sd_copi),
        .cipo(sd_cipo),
        .dclk(sd_clk),
        .cs(sd_cs),

        .address(sd_rd_addr),
        .write_trigger(write_trigger),
        .data_out(sd_byte_out),
        .data_valid(sd_data_valid),
        .byte_counter(sd_byte_counter),
        .ready(sd_ready),
        // TODO: delete debug signals when polishing up
        .in_powerup(in_powerup),
        .in_cmd0(in_cmd0),
        .in_cmd8(in_cmd8),
        .in_cmd55(in_cmd55),
        .in_acmd41(in_acmd41),
        .in_ready(in_ready),
        .in_reading(in_reading),
        .in_receiving(in_receiving),
        .cmd8_response(cmd8_response),
        .read_latency(read_latency)
    );

    logic [6:0] ss_c;
    assign ss0_c = ss_c;
    assign ss1_c = ss_c;

    seven_segment_controller mssc(
      .clk(clk_100mhz),
      .rst(sys_rst),
      .val({16'h0000, sd_signal1}),
      .cat(ss_c),
      .an({ss0_an, ss1_an})
      );

    logic [31:0] sd_rd_addr;
    logic block_parity;
    always_ff @(posedge clk_100mhz) begin
        if (sys_rst) begin
            sd_rd_addr <= 0;
            write_trigger <= 0;
            block_parity <= 0;
        end else begin
            write_trigger <= 0;
            if (write_trigger)
                sd_rd_addr <= sd_rd_addr + 1;
            if (!write_trigger && sd_ready && (sd_rd_addr < 2 || audio_process_ready && rd_ptr == 255)) begin
                write_trigger <= 1;
                block_parity <= ~block_parity;
            end
        end
    end

    // PCM FIFO
    // Reads have a two cycle delay, writes have one cycle

    logic [15:0] sd_signal1, sd_signal2;
    always_comb begin
        if (sw[15])
            pcm_signal = $signed(square_wave) >>> 4;
        else begin
            if (buffer_loaded && sd_rd_addr >= 2) begin
                pcm_signal = block_parity ? sd_signal2 : sd_signal1;
            end else
                pcm_signal = 0;
        end
    end

    // Store the last byte so that we can assemble two of them to form a complete sample
    logic [7:0] old_byte;
    logic second_byte;
    logic [7:0] wr_ptr;
    logic buffer_loaded;
    always_ff @(posedge clk_100mhz) begin
        if (sys_rst) begin
            old_byte <= 0;
            second_byte <= 0;
            wr_ptr <= 0;
            buffer_loaded <= 0;
        end else if (sd_data_valid) begin
            second_byte <= ~second_byte;
            if (!second_byte)
                old_byte <= sd_byte_out;
            else begin
                wr_ptr <= wr_ptr + 1;
                if (wr_ptr == 255)
                    buffer_loaded <= 1;
            end
        end
    end

    logic [7:0] rd_ptr;
    logic i2s_ready;
    always_ff @(posedge clk_100mhz) begin
        if (sys_rst) begin 
            rd_ptr <= 0;
        end else if (audio_process_ready && buffer_loaded && sd_rd_addr >= 2) begin
            rd_ptr <= rd_ptr + 1;
        end
    end
    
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
        .clk(clk_100mhz),
        .rst(sys_rst),
        .write(sd_data_valid & second_byte & block_parity),
        .w_addr(wr_ptr),
        .sample_in({sd_byte_out, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal1)
    );

    pcm_buffer pcm_buf2(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .write(sd_data_valid & second_byte & !block_parity),
        .w_addr(wr_ptr),
        .sample_in({sd_byte_out, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal2)
    );

    // I2S Controller

    square_wave_gen signal(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .pcm_out(square_wave)
    );

    i2s_controller i2s_con(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .sample(processedAudio),
        .ready(i2s_ready),
        .bclk(i2s_bclk),
        .ws(i2s_ws),
        .sd(i2s_sd)
    );

    // BASED ON THE Pointer logic of SD (size of addresses, increment tracj1offSet accordingly)
    // logic signed [31:0] track1offSet;
    // logic [31:0] track1Pointer;
    // logic [31:0] speed;

    // rotary_velocity_decoder #(
    //     .NUM_CYCLES(20) // TODO determine th enubmer of cyclces to calculate speed appropriately
    // ) track1Rotary(
    //     .clk(clk),
    //     .rst(rst),
    //     .a(turn_A),
    //     .b(turn_B),
    //     .counter(track1offSet)
    //     .velocity(speed)
    // )

    // // logic [31:0] final_address
    // // assign final_address_Track1 = track1offSet + track1Pointer // TODO shift track1offset

    // logic ready;
    
    //Only increment the main pointer when a ready signal is passed back from SD
    // always_ff begin
    //     if (rst) begin
    //         track1Pointer <= 0 // TODO based on where the track lies in ememory
    //     end else begin
    //         if (ready) begin
    //             track1Pointer <= track1Pointer + 1 //TODO plus however big the address is
    //         end
    //     end
    // end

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