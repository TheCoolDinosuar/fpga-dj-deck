`default_nettype none
module resampler #(
    parameter FIR_SAMPLE_WIDTH = 63
)(
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire signed [15:0] factors [FIR_SAMPLE_WIDTH-1:0],
  input wire [7:0] speed_up,
  input wire [7:0] slow_down,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);
  logic [15:0] slowed_pcm_out;
  logic [15:0] lowpass_pcm_out;
  logic upsample_valid;
  logic fir_valid;
  logic fir_ready;
  logic downsample_ready;



  upsampler slow_downer(
    .clk(clk),
    .rst(rst),
    .data_valid_in(data_valid_in),
    .pcm_data(pcm_data),
    .data_read_forward(fir_ready),
    .total(slow_down),
    .pcm_out(slowed_pcm_out),
    .data_valid_out(upsample_valid),
    .data_read_backward(data_read_backward)
  );

  fir #(
    .NUMBER_OF_SAMPLES(FIR_SAMPLE_WIDTH)
  ) low_pass (
    .clk(clk),
    .rst(rst),
    .data_valid_in(upsample_valid),
    .pcm_data(slowed_pcm_out),
    .data_read_forward(downsample_ready),
    .factors(factors),
    .pcm_out(lowpass_pcm_out),
    .data_valid_out(fir_valid),
    .data_read_backward(fir_ready)
   );

    downsampler speed_upper(
    .clk(clk),
    .rst(rst),
    .data_valid_in(fir_valid),
    .pcm_data(lowpass_pcm_out),
    .data_read_forward(data_read_forward),
    .total(speed_up),
    .pcm_out(pcm_out),
    .data_valid_out(data_valid_out),
    .data_read_backward(downsample_ready)
  );



endmodule
`default_nettype wire
