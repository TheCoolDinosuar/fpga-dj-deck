`default_nettype none
module audioPipeline #(
    parameter FIR_SAMPLE_WIDTH = 63
)(
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire signed [15:0] pcm_data,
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

  output logic signed [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);

    logic resample_valid_out;
    logic bandEqualizer_valid_out;
    logic echo_valid_out;
    logic bandEqualizer_ready;
    logic echo_ready;
    logic band_forward_ready;

    logic [15:0] resampler_pcm_out;
    logic [15:0] bandEqualizer_pcm_out;
    logic [15:0] echo_pcm_out;

    always_comb begin
        band_forward_ready = (echo) ? echo_ready : data_read_forward;
        data_valid_out = (echo) ? echo_valid_out : bandEqualizer_valid_out;
        pcm_out = (echo) ? echo_pcm_out : bandEqualizer_pcm_out;
    end


    resampler #(
        .FIR_SAMPLE_WIDTH(FIR_SAMPLE_WIDTH)
    ) audioResampler (
        .clk(clk),
        .rst(rst),

        .data_valid_in(data_valid_in),
        .pcm_data(pcm_data),
        .data_read_forward(bandEqualizer_ready),

        .factors(factors),
        .speed_up(speed_up),
        .slow_down(slow_down),

        .pcm_out(resampler_pcm_out),
        .data_valid_out(resample_valid_out),
        .data_read_backward(data_read_backward)    
    );


    bandEqualizer bandEqual (
        .clk(clk),
        .rst(rst),

        .data_valid_in(resample_valid_out),
        .pcm_data(resampler_pcm_out),
        .data_read_forward(band_forward_ready),

        .lowScale(lowScale),
        .midScale(midScale),
        .highScale(highScale),

        .pcm_out(bandEqualizer_pcm_out),
        .data_valid_out(bandEqualizer_valid_out),
        .data_read_backward(bandEqualizer_ready)    
    );

    iir_echo echo_audio (
        .clk(clk),
        .rst(rst),

        .data_valid_in(bandEqualizer_valid_out),
        .pcm_data(bandEqualizer_pcm_out),
        .data_read_forward(data_read_forward),

        .pcm_out(echo_pcm_out),
        .data_valid_out(echo_valid_out),
        .data_read_backward(echo_ready)    
    );

endmodule