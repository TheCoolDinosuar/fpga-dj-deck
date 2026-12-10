`default_nettype none
module fir #(
    parameter NUMBER_OF_SAMPLES = 63,
    parameter OUTPUT_WIDTH = 16
) (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire signed [15:0] pcm_data,
  input wire data_read_forward,

  input wire signed [15:0] factors [NUMBER_OF_SAMPLES-1:0],

  output logic signed [OUTPUT_WIDTH-1:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);


  localparam logic signed [OUTPUT_WIDTH-1:0] PCM_MAX = {
      1'b0, {(OUTPUT_WIDTH-1){1'b1}}
  };

  localparam logic signed [OUTPUT_WIDTH-1:0] PCM_MIN = {
      1'b1, {(OUTPUT_WIDTH-1){1'b0}}
  };


  logic signed [15:0] storedPCMs [NUMBER_OF_SAMPLES-1:0];
  integer i;


  typedef enum {
    WAITINGCALC = 0,
    CALCULATING = 1

  } calculating_state;


  logic signed [15:0] temp_factors [NUMBER_OF_SAMPLES -1 : 0];
  logic signed [15:0] temp_pcms [NUMBER_OF_SAMPLES -1 : 0];

  logic signed [31 + $clog2(NUMBER_OF_SAMPLES):0] runningTotal;
  calculating_state calcState;
  logic beginCalc;
  logic calcValid;

  parameter SAMPLEADDRLEN = $clog2(NUMBER_OF_SAMPLES)+1;
  logic [SAMPLEADDRLEN-1: 0] calcCounts;

  always_ff @(posedge clk) begin
    if (rst) begin
      runningTotal <= 0;
      pcm_out <= 0;
      calcState <= WAITINGCALC;
      calcValid <= 0;

    end else begin
      if (calcState == WAITINGCALC) begin
        runningTotal <= 0;
        calcValid <= 0;
        if (beginCalc) begin
          for (i=0; i< NUMBER_OF_SAMPLES; i=i+1) begin
            temp_factors[i] <= $signed(factors[i]);
            temp_pcms[i] <= $signed(storedPCMs[i]);
          end
          calcState <= CALCULATING;
          calcCounts <= 0;
        end
      end else if (calcState == CALCULATING) begin
        if (calcCounts == NUMBER_OF_SAMPLES) begin
          calcValid <= 1;

          if ((runningTotal >>> 15) > PCM_MAX)
              pcm_out <= PCM_MAX;
          else if ((runningTotal >>> 15) < PCM_MIN)
              pcm_out <= PCM_MIN;
          else
              pcm_out <= runningTotal >>> 15;

          calcState <= WAITINGCALC;
        end else begin
          runningTotal <= runningTotal + temp_pcms[0] * temp_factors[0];
          for (i=0; i< NUMBER_OF_SAMPLES-1; i=i+1) begin
            temp_factors[i] <= temp_factors[i+1];
            temp_pcms[i] <= temp_pcms[i+1];

          end
          temp_factors[NUMBER_OF_SAMPLES-1] <= temp_factors[0];
          temp_pcms[NUMBER_OF_SAMPLES - 1] <= temp_pcms[0];
          calcCounts <= calcCounts + 1;
        end
      end
    end
    
  end


  typedef enum {
    WAITING = 0,
    // TODO: define the rest of the states your receiver needs to operate
    AWAITCALC = 1,
    SENDING = 2
  } handshake_state;

  handshake_state state;


  always_ff @(posedge clk ) begin
    if (rst) begin
      for (i=0; i< NUMBER_OF_SAMPLES; i=i+1) begin
        storedPCMs[i] <=0;
      end
      data_valid_out <= 0;
      data_read_backward <= 0;
      state <= WAITING;
      beginCalc <= 0;
    end else begin

      if(state == WAITING) begin
        data_read_backward <= 0;
        if (data_valid_in) begin
          for (i = 1; i < NUMBER_OF_SAMPLES; i = i+1) begin
            storedPCMs[i] <= storedPCMs[i-1];
          end
          storedPCMs[0] <= pcm_data;
          beginCalc <= 1;
          state <= AWAITCALC;
          data_read_backward <= 1;
        end
      end else if (state == AWAITCALC) begin
        beginCalc <= 0;
        data_read_backward <= 0;
        if (calcValid) begin
          data_valid_out <= 1;
          state <= SENDING;
        end
      end else if (state == SENDING) begin
        if (data_read_forward) begin
          data_read_backward <= 0;
          data_valid_out <= 0;
          state <= WAITING;
        end
      end
      
  end

  end
  


endmodule

`default_nettype wire
