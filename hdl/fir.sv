`default_nettype none
`timescale 1ns / 1ps
module fir #(
    parameter NUMBER_OF_SAMPLES = 4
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
  logic [15:0] storedPCMs [NUMBER_OF_SAMPLES-1:0];
  integer i;
  logic [31:0] intermediate;

  //Might not meet timing come back if it doesn't and pipline it
  always_comb begin
    intermediate = 0;
    for (i = 0; i< NUMBER_OF_SAMPLES;i=i+1) begin
        intermediate = intermediate + factors[i] * storedPCMs[i];
    end
    pcm_out = intermediate >> 8;
  end



  always_ff @(posedge clk ) begin
    if (rst) begin
      for (i=0; i< NUMBER_OF_SAMPLES; i=i+1) begin
        storedPCMs[i] <=0;
      end
    end else begin
      data_read_backward <= 0;
      data_valid_out <= 0;
      if (data_read_forward & data_valid_in) begin
        data_read_backward <= 1;
        data_valid_out <= 1;
        for (i = 1; i < NUMBER_OF_SAMPLES; i = i+1) begin
            storedPCMs[i] <= storedPCMs[i-1];
        end
        storedPCMs[0] <= pcm_data;
    end
  end

  end
  


endmodule

`default_nettype wire
