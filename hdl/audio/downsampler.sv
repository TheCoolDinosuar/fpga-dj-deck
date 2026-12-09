`default_nettype none
module downsampler (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [10:0] total,

  output logic [15:0] pcm_out ,
  output logic data_valid_out,
  output logic data_read_backward
);
  parameter PCM_DATA_SIZE = 16;


  typedef enum {
    WAITING = 0,
    // TODO: define the rest of the states your receiver needs to operate
    SENDING = 1,
    CONSUMING = 2
  } handshake_state;

  handshake_state state;

  logic [10:0] counter = 0;

  always_ff @(posedge clk ) begin
    if (rst) begin
      counter <= 0;
      data_read_backward <= 0;
      data_valid_out <= 0;
      pcm_out <= 0;
      state <= WAITING;
    end else begin
      if (state == WAITING) begin
        if (data_valid_in) begin
          pcm_out <= pcm_data;
          data_valid_out <= 1;
          data_read_backward <= 1;
          state <= SENDING;
        end
      end else if (state == SENDING) begin
        data_read_backward <= 0;
        if (data_read_forward) begin
          data_valid_out <= 0;
          if (total == 1)begin
            state <= WAITING;
          end else begin
            state <= CONSUMING;
            counter <= 0;
          end
          
        end
      end else if (state == CONSUMING) begin
        data_read_backward <= 0;
        if (data_valid_in & ~ data_read_backward) begin
          data_read_backward <= 1;
          if (counter == total - 2) begin
            state <= WAITING;
          end
          counter = counter + 1;
        end
      end


    end
  end
  


endmodule

`default_nettype wire

/* 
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
        data_valid_out <= 0;
        data_read_backward <= 1;
        if (data_valid_in) begin
          counter <= counter + 1;
        end
      end */