`default_nettype none
module twoTrack #(
    parameter FIR_SAMPLE_WIDTH = 63
)(
  input wire clk,
  input wire rst,
  
  //Both Tracks PCM
  input wire data_valid_in1,
  input wire signed [15:0] pcm_data1,

  input wire data_valid_in2,
  input wire signed [15:0] pcm_data2,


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
  input wire [7:0] track1Weight,
  input wire [7:0] track2Weight,

  output logic signed [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward1,
  output logic data_read_backward2
);

    typedef enum {
        WAITING = 0,
        // TODO: define the rest of the states your receiver needs to operate
        MIXING = 1,
        SENDING = 2
    } handshake_state;

    handshake_state state;

    logic track1_read;
    logic track2_read;
    logic signed [15:0] track1_out;
    logic signed [15:0] track2_out;

    logic track1_valid;
    logic track2_valid;

    logic signed [15:0] stored_pcm1;
    logic track1_stored_valid;

    logic signed [15:0] stored_pcm2;
    logic track2_stored_valid;

    logic signed [24:0] intermediate;
    assign intermediate = ($signed({1'b0, track1Weight}) * stored_pcm1 + $signed({ 1'b0, track2Weight}) * stored_pcm2) >>> 8;

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= WAITING;
            track1_stored_valid <= 0;
            track2_stored_valid <= 0;
            stored_pcm1 <= 0;
            stored_pcm2 <= 0;
            track1_read <= 0;
            track2_read <= 0;
            pcm_out <= 0;
            data_valid_out <= 0;
        end else begin
            if (state == WAITING) begin
                track1_read <= 0;
                track2_read <= 0;

                if (track1_valid & ~track1_stored_valid) begin
                    track1_stored_valid <= 1;
                    stored_pcm1 <= track1_out;
                    track1_read <= 1;
                end

                if (track2_valid & ~track2_stored_valid) begin
                    track2_stored_valid <= 1;
                    stored_pcm2 <= track2_out;
                    track2_read <= 1;
                end

                if (track1_stored_valid & track2_stored_valid) begin
                    state <= MIXING;
                    track1_stored_valid <= 0;
                    track2_stored_valid <= 0;
                end
            end else if (state == MIXING) begin
                if (intermediate > 32767)
                    pcm_out <= 16'sh7fff;
                else if (intermediate < -32768)
                    pcm_out <= 16'sh8000;
                else
                    pcm_out <= intermediate;
                data_valid_out <= 1;
                state <= SENDING;
            end else if (state == SENDING) begin
                if (data_read_forward) begin
                    data_valid_out <= 0;
                    state <= WAITING;
                end
            end
        end
    end



    audioPipeline #(
        .FIR_SAMPLE_WIDTH(63)
    ) track1 (
        .clk(clk),
        .rst(rst),

        .data_valid_in(data_valid_in1),
        .pcm_data(pcm_data1),
        .data_read_forward(track1_read),
        
        //Resampling inputs
        .factors(factors1),
        .speed_up(speed_up1),
        .slow_down(slow_down1),

        //BandEqualizer inputs
        .lowScale(lowScale1),
        .midScale(midScale1),
        .highScale(highScale1),

        //Echo inputs
        .echo(echo1),

        .pcm_out(track1_out),
        .data_valid_out(track1_valid),
        .data_read_backward(data_read_backward1)
    );



    audioPipeline #(
        .FIR_SAMPLE_WIDTH(63)
    ) track2 (
        .clk(clk),
        .rst(rst),

        .data_valid_in(data_valid_in2),
        .pcm_data(pcm_data2),
        .data_read_forward(track2_read),
        
        //Resampling inputs
        .factors(factors2),
        .speed_up(speed_up2),
        .slow_down(slow_down2),

        //BandEqualizer inputs
        .lowScale(lowScale2),
        .midScale(midScale2),
        .highScale(highScale2),

        //Echo inputs
        .echo(echo2),

        .pcm_out(track2_out),
        .data_valid_out(track2_valid),
        .data_read_backward(data_read_backward2)
    );


/*

module audioPipeline #(
    parameter FIR_SAMPLE_WIDTH = 63
)(
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,
  
  //Resampling inputs
  input wire signed [15:0] factors [FIR_SAMPLE_WIDTH-1:0],
  input wire [7:0] speed_up,
  input wire [7:0] slow_down,

  //BandEqualizer inputs
  input wire [7:0] lowScale,
  input wire [7:0] midScale,
  input wire [7:0] highScale,

  //Echo inputs
  input wire echo,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
  */

endmodule