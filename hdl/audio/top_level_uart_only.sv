`default_nettype none // prevents system from inferring an undeclared logic (good practice)

module top_level_uart_only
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
    output logic debug_uart_txd     //change name of pmodb[5] in default xdc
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
        .din(douta),
        .trigger(trans_valid),
        .busy(trasmiterBusy),
        .dout(uart_txd)
    );


    parameter BRAM_WIDTH = 8;
    parameter BRAM_DEPTH = 40_000; // 40_000 samples = 5 seconds of samples at 8kHz sample
    parameter ADDR_WIDTH = $clog2(BRAM_DEPTH);

    // only using port a for reads: we only use dout
    logic [BRAM_WIDTH-1:0]     douta;
    logic [ADDR_WIDTH-1:0]     addra;

    // only using port b for writes: we only use din
    logic [BRAM_WIDTH-1:0]     dinb;
    logic [ADDR_WIDTH-1:0]     addrb;

    xilinx_true_dual_port_read_first_2_clock_ram
    #(  .RAM_WIDTH(BRAM_WIDTH),
        .RAM_DEPTH(BRAM_DEPTH)
    ) audio_bram(
        // PORT A:
        .addra(addra),
        .dina(0), // we only use port A for reads!
        .clka(clk_100mhz),
        .wea(1'b0), // read only
        .ena(1'b1),
        .rsta(sys_rst),
        .regcea(1'b1),
        .douta(douta),
        // PORT B:
        .addrb(addrb),
        .dinb(dinb),
        .clkb(clk_100mhz),
        .web(receive_valid), // write always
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
    ) portBCounter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(receive_valid),
        .count(addrb)
    );

    evt_counter 
    #(
        .MAX_COUNT(BRAM_DEPTH)
    ) portACounter(
        .clk(clk_100mhz),
        .rst(sys_rst),
        .evt(trans_valid),
        .count(addra)
    );





    
endmodule // top_level

`default_nettype wire