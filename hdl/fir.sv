`default_nettype none
`timescale 1ns / 1ps
module fir (
    parameter NUMBER_OF_SAMPLES = 4
) (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [NUMBER_OF_SAMPLES-1:0] factors,

  output logic pcm_out [15:0],
  output logic data_valid_out,
  output logic data_read_backward,
);
  logic [15:0] storedPCMs [NUMBER_OF_SAMPLES-1:0]
  integer i;

  //Might not meet timing come back if it doesn't and pipline it
  always_comb begin
    pcm_out <= 0
    for (i = 0; i< NUMBER_OF_SAMPLES;i=i+1) begin
        pcm_out <= pcm_out + factors[i] * storedPCMs[i]
    end
  end



  always_ff @(posedge clk ) begin
    if (rst) begin
      storedPCMs <= 0
    end else begin
      data_read_backward <= 0;
      data_valid_out <= 0;
      if (data_read_forward & data_valid_in) begin
        data_read_backward <= 1
        data_valid_out <= 1
        storedPCMs <= {storedPCMs[NUMBER_OF_SAMPLES -2 :0], pcm_data}
    end
  end

  end
  


endmodule

`default_nettype wire
