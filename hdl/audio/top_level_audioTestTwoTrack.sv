`default_nettype none // prevents system from inferring an undeclared logic (good practice)

module top_level_audioTestTwoTrack
    (
    input wire              clk_100mhz, //100 MHz onboard clock
    input wire [15:0]       sw, //all 16 input slide switches
    input wire [3:0]        btn, //all four momentary button switches
    output logic [15:0]     led, //16 green output LEDs (located right above switches)
    output logic [2:0]      rgb0, //RGB channels of RGB LED0
    output logic [2:0]      rgb1, //RGB channels of RGB LED1
    output logic            spkl, spkr, // left and right channels of line out port
    input wire              cipo, // SPI controller-in peripheral-out
    output logic            copi, dclk, cs, // SPI controller output signals
    input wire              uart_rxd, // UART computer->FPGA
    output logic            uart_txd, // UART FPGA->computer

    //debug ports:
    output logic debug_copi,        //change name of pmodb[0] in default xdc
    output logic debug_cipo,        //change name of pmodb[1] in default xdc
    output logic debug_dclk,        //change name of pmodb[2] in default xdc
    output logic debug_cs,          //change name of pmodb[3] in default xdc
    output logic debug_uart_rxd,    //change name of pmodb[4] in default xdc
    output logic debug_uart_txd,     //change name of pmodb[5] in default xdc

    output logic [3:0] ss0_an,//anode control for upper four digits of seven-seg display
    output logic [3:0] ss1_an,//anode control for lower four digits of seven-seg display


    output logic [6:0] ss0_c, //cathode controls for the segments of upper four digits
    output logic [6:0] ss1_c //cathode controls for the segments of lower four digits
    );

    //shut up those rgb LEDs for now (active high):
    assign rgb1 = 0; //set to 0.
    assign rgb0 = 0; //set to 0.

    //have btnd control system reset
    logic   sys_rst;
    assign sys_rst = btn[0];

    //debug connections:
    assign debug_copi       = copi;
    assign debug_cipo       = cipo;
    assign debug_dclk       = dclk;
    assign debug_cs         = cs;
    assign debug_uart_rxd   = uart_rxd;
    assign debug_uart_txd   = uart_txd;


    logic [15:0] counterAudioOut;
    logic [15:0] counterAudioReady;

    always_ff @(posedge clk_100mhz ) begin
        if (sys_rst) begin
            counterAudioOut <= 0;
            counterAudioReady <= 0;
        end else begin
            if (audio_process_valid) begin
                counterAudioOut <= counterAudioOut + 1;
            end

            if (audio_process_ready1) begin
                counterAudioReady <= counterAudioReady + 1;
            end
        end
    end

    // compute a
    logic [6:0] ss_c; //used to grab output cathode signal for 7s leds

    seven_segment_controller mssc(
      .clk(clk_100mhz),
      .rst(sys_rst),
      .val({counterAudioReady, counterAudioOut}),
      .cat(ss_c),
      .an({ss0_an, ss1_an})
      );
    

    assign ss0_c = ss_c; //control upper four digit's cathodes!
    assign ss1_c = ss_c; //same as above but for lower four digits!


    localparam CYCLES_PER_TRIGGER = 12500; // MUST CHANGE

    logic [31:0]    trigger_count;
    logic           read_trigger;

    counter counter_8khz_trigger
    (   .clk(clk_100mhz),
        .rst(sys_rst),
        .period(CYCLES_PER_TRIGGER),
        .count(trigger_count)
    );
    assign read_trigger = (trigger_count == 0) ? 1 : 0; // MUST CHANGE



    // Data Buffer SPI-UART
    // TODO: write some sequential logic to keep track of whether the
    //  current audio_sample is waiting to be sent,
    //  and to set the uart_transmit inputs appropriately.
    //  **be sure to only ever set uart_data_valid high if sw[0] is on,
    //  so we only send data on UART when we're trying to receive it!
    logic                      audio_sample_waiting;
    logic [7:0]                uart_data_in;
    logic                      uart_data_valid;
    logic                      uart_busy;
    // UART Transmitter to FTDI223

    logic receive_valid;

    // Synchronizer (Lecture 5)
    // TODO: pass your uart_rx data through a couple buffer synchronization flip-flops,
    // save yourself the pain of metastability!
    // uart_rxd should drive uart_rx_buf0 should drive uart_rx_buf1, all sequentially
    logic                      uart_rx_buf0, uart_rx_buf1;
    always_ff @(posedge clk_100mhz) begin
        uart_rx_buf0 <= uart_rxd;
        uart_rx_buf1 <= uart_rx_buf0;
    end


    uart_receive #(
        .BAUD_RATE(115200), 
        .INPUT_CLOCK_FREQ(100000000)
    ) uart_rec (
        .clk(clk_100mhz),
        .rst(sys_rst),
        .din(uart_rx_buf1),
        .dout_valid(receive_valid),
        .dout(dinb)
    );

    logic trasmiterBusy;
    logic trans_valid;
    always_ff @(posedge clk_100mhz ) begin
        trans_valid <= 0;
        if (~trasmiterBusy & read_trigger) begin
            trans_valid <= 1;
        end
    end


    uart_transmit #(
        .BAUD_RATE(115200), 
        .INPUT_CLOCK_FREQ(100000000)
    ) uart_trans (
        .clk(clk_100mhz),
        .rst(sys_rst),
        .din(processedAudio[15:8] ^ 8'h80),
        .trigger(audio_process_valid),
        .busy(trasmiterBusy),
        .dout(uart_txd)
    );


    parameter BRAM_WIDTH = 8;
    parameter BRAM_DEPTH = 40_000; // 40_000 samples = 5 seconds of samples at 8kHz sample
    parameter ADDR_WIDTH = $clog2(BRAM_DEPTH);

    // only using port a for reads: we only use dout
    logic [BRAM_WIDTH-1:0]     douta1;
    logic [ADDR_WIDTH-1:0]     addra1;

    logic [BRAM_WIDTH-1:0]     douta2;
    logic [ADDR_WIDTH-1:0]     addra2;

    // only using port b for writes: we only use din
    logic [BRAM_WIDTH-1:0]     dinb;
    logic [ADDR_WIDTH-1:0]     addrb1;
    logic [ADDR_WIDTH-1:0]     addrb2;


    xilinx_true_dual_port_read_first_2_clock_ram
    #(  .RAM_WIDTH(BRAM_WIDTH),
        .RAM_DEPTH(BRAM_DEPTH)
    ) audio_bram1(
        // PORT A:
        .addra(addra1),
        .dina(0), // we only use port A for reads!
        .clka(clk_100mhz),
        .wea(1'b0), // read only
        .ena(1'b1),
        .rsta(sys_rst),
        .regcea(1'b1),
        .douta(douta1),
        // PORT B:
        .addrb(addrb1),
        .dinb(dinb),
        .clkb(clk_100mhz),
        .web(receive_valid & sw[3]), //  write always
        .enb(1'b1),
        .rstb(sys_rst),
        .regceb(1'b1),
        .doutb() // we only use port B for writes!
    );

    xilinx_true_dual_port_read_first_2_clock_ram
    #(  .RAM_WIDTH(BRAM_WIDTH),
        .RAM_DEPTH(BRAM_DEPTH)
    ) audio_bram2(
        // PORT A:
        .addra(addra2),
        .dina(0), // we only use port A for reads!
        .clka(clk_100mhz),
        .wea(1'b0), // read only
        .ena(1'b1),
        .rsta(sys_rst),
        .regcea(1'b1),
        .douta(douta2),
        // PORT B:
        .addrb(addrb2),
        .dinb(dinb),
        .clkb(clk_100mhz),
        .web(receive_valid & ~sw[3]), // write always
        .enb(1'b1),
        .rstb(sys_rst),
        .regceb(1'b1),
        .doutb() // we only use port B for writes!
    );


        // TODO: instantiate another event counter that increments with each new UART data byte
    // for addressing the (port B) place to send our UART_RX data!
    // reminder TODO: go up to your PWM module, wire up the speaker to play the data from port A dout.
    evt_counter 
    #(
        .MAX_COUNT(BRAM_DEPTH)
    ) portB1Counter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(receive_valid & sw[3]),
        .count(addrb1)
    );

    evt_counter 
    #(
        .MAX_COUNT(BRAM_DEPTH)
    ) portB2Counter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(receive_valid & ~sw[3]),
        .count(addrb2)
    );

    evt_counter 
    #(
        .MAX_COUNT(BRAM_DEPTH)
    ) portA1Counter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(audio_process_ready1),
        .count(addra1)
    );

    evt_counter 
    #(
        .MAX_COUNT(BRAM_DEPTH)
    ) portA2Counter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(audio_process_ready2),
        .count(addra2)
    );





    // Audio Processing Logic
    logic [15:0] processedAudio;
    logic audio_process_valid;

    //Two Different tracks

    //********************************************* Track 1 ***************************************************
    logic audio_process_ready1;


    logic valid_add11;
    logic valid_add21;
    logic valid_add31;
    logic valid_addr1;

    always_ff @(posedge clk_100mhz ) begin

        if (sys_rst || audio_process_ready1) begin
            valid_addr1 <= 0;
            valid_add11 <= 0;
            valid_add21 <= 0;
            valid_add31 <= 0;
        end else begin
            valid_addr1 <= 1;
            valid_add11 <= valid_addr1;
            valid_add21 <= valid_add11;
            valid_add31 <= valid_add21;
        end
    end

    logic signed [15:0] convertedDouta1;
    assign convertedDouta1 = $signed({douta1 ^ 8'h80, 8'h00});



    //********************************************* Track 2 ***************************************************
    logic audio_process_ready2;


    logic valid_add12;
    logic valid_add22;
    logic valid_add32;
    logic valid_addr2;

    always_ff @(posedge clk_100mhz ) begin

        if (sys_rst || audio_process_ready2) begin
            valid_addr2 <= 0;
            valid_add12 <= 0;
            valid_add22 <= 0;
            valid_add32 <= 0;
        end else begin
            valid_addr2 <= 1;
            valid_add12 <= valid_addr2;
            valid_add22 <= valid_add12;
            valid_add32 <= valid_add22;
        end
    end

    logic signed [15:0] convertedDouta2;
    assign convertedDouta2 = $signed({douta2 ^ 8'h80, 8'h00});
    //Band Equalizer Controls

    logic [7:0] lowScale;
    logic [7:0] midScale;
    logic [7:0] highScale;

    assign highScale = {sw[9], sw[8], 6'b000000};
    assign midScale = {sw[7], sw[6], 6'b000000};
    assign lowScale = {sw[5], sw[4], 6'b000000};

    //Retrieve coef vals
    logic [4:0] speed;

    assign speed = sw[15:11];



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


    //Mixer Logic
    logic [7:0] track1Weight;
    logic [7:0] track2Weight;
    assign track1Weight = 8'b11_111_111;
    assign track2Weight = 8'b11_111_111;
    /*
    module twoTrack #(
        parameter FIR_SAMPLE_WIDTH = 63
    )(
    input wire clk,
    input wire rst,
    
    //Both Tracks PCM
    input wire data_valid_in1,
    input wire [15:0] pcm_data1,

    input wire data_valid_in2,
    input wire [15:0] pcm_data2,


    input wire data_read_forward, //MIC ready signal

    //Factors
    input wire signed [15:0] factors1 [FIR_SAMPLE_WIDTH-1:0],
    input wire [7:0] speed_up1,
    input wire [7:0] slow_down1,

    input wire signed [15:0] factors2 [FIR_SAMPLE_WIDTH-1:0],
    input wire [7:0] speed_up2,
    input wire [7:0] slow_down2,

    //BandEqualizer inputs
    input wire [7:0] lowScale1,
    input wire [7:0] midScale1,
    input wire [7:0] highScale1,

    input wire [7:0] lowScale2,
    input wire [7:0] midScale2,
    input wire [7:0] highScale2,

    //Echo inputs
    input wire echo1,
    input wire echo2,

    //Mixing Weights
    input wire track1Weight,
    input wire track2Weight,

    output logic [15:0] pcm_out,
    output logic data_valid_out,
    output logic data_read_backward1,
    output logic data_read_backward2
    ); */

    twoTrack two_track_pipe (
        .clk(clk_100mhz),
        .rst(sys_rst),

        .data_valid_in1(valid_add31 & sw[0]),
        .pcm_data1(convertedDouta1),

        .data_valid_in2(valid_add32 & sw[0]),
        .pcm_data2(convertedDouta2),

        .data_read_forward(~trasmiterBusy),

        .factors1(coef),
        .speed_up1(speed_dout[4:0]),
        .slow_down1(speed_dout[8:5]),
        .factors2(coef),
        .speed_up2(speed_dout[4:0]),
        .slow_down2(speed_dout[8:5]),

        .lowScale1(lowScale),
        .midScale1(midScale),
        .highScale1(highScale),
        .lowScale2(lowScale),
        .midScale2(midScale),
        .highScale2(highScale),
        
        .echo1(sw[10]),
        .echo2(sw[10]),

        .track1Weight(track1Weight),
        .track2Weight(track2Weight),

        .pcm_out(processedAudio),
        .data_valid_out(audio_process_valid),
        .data_read_backward1(audio_process_ready1),
        .data_read_backward2(audio_process_ready2)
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

    
endmodule // top_level

`default_nettype wire