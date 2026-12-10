`default_nettype none
module bandEqualizer (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire signed [15:0] pcm_data,
  input wire data_read_forward,

  input wire [7:0] lowScale,
  input wire [7:0] midScale,
  input wire [7:0] highScale,

  output logic signed [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);

    //Factors are preset for low mid and high frequencies
    localparam logic signed [63*16 -1:0] LOW_COEFFS = {
        16'sd27,  16'sd28,  16'sd31,  16'sd36,
        16'sd43,  16'sd51,  16'sd62,  16'sd74,
        16'sd88,  16'sd104, 16'sd121, 16'sd140,
        16'sd160, 16'sd181, 16'sd203, 16'sd226,
        16'sd249, 16'sd273, 16'sd296, 16'sd319,
        16'sd341, 16'sd363, 16'sd383, 16'sd402,
        16'sd419, 16'sd434, 16'sd448, 16'sd459,
        16'sd468, 16'sd474, 16'sd478, 16'sd480,
        16'sd478, 16'sd474, 16'sd468, 16'sd459,
        16'sd448, 16'sd434, 16'sd419, 16'sd402,
        16'sd383, 16'sd363, 16'sd341, 16'sd319,
        16'sd296, 16'sd273, 16'sd249, 16'sd226,
        16'sd203, 16'sd181, 16'sd160, 16'sd140,
        16'sd121, 16'sd104, 16'sd88,  16'sd74,
        16'sd62,  16'sd51,  16'sd43,  16'sd36,
        16'sd31,  16'sd28,  16'sd27
    };
    localparam logic signed [63*16 -1:0] MID_COEFFS = {
        -16'sd23,   -16'sd41,   -16'sd60,   -16'sd74,
        -16'sd77,   -16'sd64,   -16'sd37,   -16'sd4,
        16'sd13,   -16'sd6,    -16'sd77,   -16'sd193,
        -16'sd326,  -16'sd427,  -16'sd445,  -16'sd352,
        -16'sd160,   16'sd67,    16'sd226,   16'sd216,
        -16'sd29,   -16'sd487,  -16'sd1043, -16'sd1499,
        -16'sd1628, -16'sd1250, -16'sd297,   16'sd1138,
        16'sd2814,  16'sd4388,  16'sd5508,  16'sd5914,
        16'sd5508,  16'sd4388,  16'sd2814,  16'sd1138,
        -16'sd297,  -16'sd1250, -16'sd1628, -16'sd1499,
        -16'sd1043, -16'sd487,  -16'sd29,    16'sd216,
        16'sd226,   16'sd67,   -16'sd160,  -16'sd352,
        -16'sd445,  -16'sd427,  -16'sd326,  -16'sd193,
        -16'sd77,   -16'sd6,     16'sd13,   -16'sd4,
        -16'sd37,   -16'sd64,   -16'sd77,   -16'sd74,
        -16'sd60,   -16'sd41,   -16'sd23
    };
    localparam logic signed [63*16 -1:0] HIGH_COEFFS = {
        -16'sd4,     16'sd13,    16'sd28,    16'sd37,
        16'sd34,    16'sd13,   -16'sd25,   -16'sd70,
        -16'sd101,  -16'sd97,   -16'sd44,    16'sd53,
        16'sd166,   16'sd246,   16'sd242,   16'sd126,
        -16'sd89,   -16'sd339,  -16'sd522,  -16'sd534,
        -16'sd312,   16'sd125,   16'sd660,   16'sd1097,
        16'sd1209,  16'sd815,  -16'sd150,  -16'sd1597,
        -16'sd3282, -16'sd4862, -16'sd5987,  16'sd26374,
        -16'sd5987, -16'sd4862, -16'sd3282, -16'sd1597,
        -16'sd150,   16'sd815,   16'sd1209,  16'sd1097,
        16'sd660,   16'sd125,  -16'sd312,  -16'sd534,
        -16'sd522,  -16'sd339,  -16'sd89,    16'sd126,
        16'sd242,   16'sd246,   16'sd166,   16'sd53,
        -16'sd44,   -16'sd97,   -16'sd101,  -16'sd70,
        -16'sd25,    16'sd13,    16'sd34,    16'sd37,
        16'sd28,    16'sd13,   -16'sd4
    };



    wire signed [15:0] lowCoefs [62:0];
    wire signed [15:0] midCoefs [62:0];
    wire signed [15:0] highCoefs [62:0];
    genvar i;
    generate
        for (i = 0; i< 63; i=i + 1) begin: loop
            assign lowCoefs[i] = LOW_COEFFS[(62-i)*16+15: (62-i)*16];
            assign midCoefs[i] = MID_COEFFS[(62-i)*16+15: (62-i)*16];
            assign highCoefs[i] = HIGH_COEFFS[(62-i)*16+15: (62-i)*16];
        end
    endgenerate

    typedef enum {
        WAITING = 0,
        WAITINGPROC = 1,
        // TODO: define the rest of the states your receiver needs to operate
        SENDING = 2
    } handshake_state;

    handshake_state state;

    logic stalled_valid_in;
    logic signed [15:0] stalled_pcm;

    logic lowValidOut;
    logic midValidOut;
    logic highValidOut;

    logic lowReadBack;
    logic midReadBack;
    logic highReadBack;

    logic signed [17:0] lowValidPCMOut;
    logic signed[17:0] midValidPCMOut;
    logic signed [17:0] highValidPCMOut;

    logic dataReady;
    logic [2:0] readCounters;


    logic signed [25:0] lowProduct;
    logic signed [25:0] midProduct;
    logic signed [25:0] highProduct;
    logic signed [27:0] total;


    always_comb begin
        lowProduct = $signed({1'b0, lowScale}) * lowValidPCMOut;
        midProduct = $signed({1'b0, midScale})  * midValidPCMOut;
        highProduct = $signed({1'b0, highScale})  * highValidPCMOut;
        total = lowProduct + midProduct + highProduct;
        
    end


    always_ff @(posedge clk) begin
        if (rst) begin
            dataReady <= 0;
            data_valid_out <= 0;
            pcm_out <= 0;
            data_read_backward <= 0;
            readCounters <= 0;
            stalled_valid_in <=0;
            stalled_pcm<= 0;
            state <= WAITING;
        end else begin
            if (state == WAITING) begin
                data_read_backward <= 0;
                if (data_valid_in) begin
                    data_read_backward <= 1;
                    stalled_valid_in <= 1;
                    stalled_pcm <= pcm_data;
                    state <= WAITINGPROC;
                end
            end else if (state == WAITINGPROC) begin
                data_read_backward <= 0;
                stalled_valid_in <= 0;
                if (lowValidOut & highValidOut & midValidOut) begin
                    dataReady <= 1;
                    data_valid_out <= 1;
                    if ((total >>> 8) > 32767)
                        pcm_out <= 16'sh7fff;
                    else if ((total >>> 8) < -32768)
                        pcm_out <= 16'sh8000;
                    else
                        pcm_out <= total >>> 8;
                    state <= SENDING;
                end
            end else if (state == SENDING) begin
                dataReady<=0;
                if (data_read_forward) begin
                    state <= WAITING;
                    data_valid_out <= 0;
                    data_read_backward <= 0;
                end
            end
        end
        
    end
    
    
    fir #(
        .NUMBER_OF_SAMPLES(63),
        .OUTPUT_WIDTH(18)
    ) lowPass (
        .clk(clk),
        .rst(rst),
        .data_valid_in(stalled_valid_in),
        .pcm_data(stalled_pcm),
        .data_read_forward(dataReady), // TODO
        .factors(lowCoefs),
        .pcm_out(lowValidPCMOut), //TODO
        .data_valid_out(lowValidOut), //TODO
        .data_read_backward(lowReadBack) // TODO
    );

    fir #(
        .NUMBER_OF_SAMPLES(63),
        .OUTPUT_WIDTH(18)
    ) midPass (
        .clk(clk),
        .rst(rst),
        .data_valid_in(stalled_valid_in),
        .pcm_data(stalled_pcm),
        .data_read_forward(dataReady), // TODO
        .factors(midCoefs),
        .pcm_out(midValidPCMOut), //TODO
        .data_valid_out(midValidOut), //TODO
        .data_read_backward(midReadBack) // TODO
    );

    fir #(
        .NUMBER_OF_SAMPLES(63),
        .OUTPUT_WIDTH(18)
    ) highPass (
        .clk(clk),
        .rst(rst),
        .data_valid_in(stalled_valid_in),
        .pcm_data(stalled_pcm),
        .data_read_forward(dataReady), // TODO
        .factors(highCoefs),
        .pcm_out(highValidPCMOut), //TODO
        .data_valid_out(highValidOut), //TODO
        .data_read_backward(highReadBack)// TODO
    );

/*
module fir #(
    parameter NUMBER_OF_SAMPLES = 8
) (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [7:0] factors [NUMBER_OF_SAMPLES-1:0],

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);
*/


endmodule
`default_nettype wire
