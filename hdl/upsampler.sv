`default_nettype none
module upsampler (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [10:0] total,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);
  parameter PCM_DATA_SIZE = 16;
  logic [10:0] counter = 0;

  always_ff @(posedge clk ) begin
    if (rst) begin
      counter <= 0;
      data_read_backward <= 0;
      data_valid_out <= 0;
      pcm_out <= 0;
    end else begin
      if (counter == total - 1) begin
        if (data_valid_in) begin
          pcm_out <= pcm_data;
          data_valid_out <= 1;
          if (data_read_forward) begin
            counter <= 0;
            data_read_backward <= 1;
          end else begin
            data_read_backward <= 0;       
          end
        end else begin
          data_valid_out <= 0;
          data_read_backward <= 0;
        end
      end else begin
        pcm_out <= 0;
        data_valid_out <= 1;
        data_read_backward <= 0;
        if (data_read_forward) begin
          counter <= counter + 1;
        end
      end

    end
  end

  
  


endmodule

`default_nettype wire
