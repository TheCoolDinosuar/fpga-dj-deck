module spi_con
     #(parameter DATA_WIDTH = 8,
       parameter DATA_CLK_PERIOD = 100
      )
    (   input wire   clk, //system clock (100 MHz)
        input wire   rst, //reset in signal
        input wire   [DATA_WIDTH-1:0] data_in, //data to send
        input wire   trigger, //start a transaction
        output logic [DATA_WIDTH-1:0] data_out, //data received!
        output logic data_valid, //high when output data is present.
 
        output logic copi, //(Controller-Out-Peripheral-In)
        input wire   cipo, //(Controller-In-Peripheral-Out)
        output logic dclk, //(Data Clock)
        output logic cs // (Chip Select)
 
      );
  logic [DATA_WIDTH-1:0] data_to_send;
  logic [DATA_WIDTH-1:0] data_received;
  logic [31:0] num_bits_sent;
  logic [31: 0] counter;
  logic old_dclk;
  localparam HALF_PERIOD = DATA_CLK_PERIOD >> 1;
  localparam REAL_PERIOD = HALF_PERIOD << 1;

  always_ff @(posedge clk) begin
    if (rst) begin // reset all signals
        data_out <= 0;
        data_valid <= 0;
        copi <= 0;
        dclk <= 0;
        cs <= 1;
        data_to_send <= 0;
        data_received <= 0;
        old_dclk <= 0;
        counter <= 0;
        num_bits_sent <= 0;
    end else begin
        data_valid <= 0;
        if (trigger) begin // on trigger, read in data and set cs to low, start dclk
            data_to_send <= data_in;
            cs <= 0;
            data_out <= 0;
            data_received <= 0;
            counter <= 0;
        end else if (!cs) begin // when cs is low, start doing stuff
            old_dclk <= dclk;
            if (counter == HALF_PERIOD - 1)
                dclk <= 1;
            // increase the counter, or overflow it
            else if (counter == REAL_PERIOD - 1) begin
                counter <= 0;
                dclk <= 0;
            end else
                counter <= counter + 1;
            // send out the bit currently indexed by num_bits_sent on the falling edge or at the start
            if (counter == 0 || (old_dclk && !dclk)) begin
                copi <= data_to_send[DATA_WIDTH-1];
                data_to_send <= data_to_send << 1;
            end
            // read in the bit currently indexed by num_bits_sent on the rising edge
            if (!old_dclk && dclk) begin
                data_received <= (data_received << 1) + cipo;
                if (num_bits_sent == DATA_WIDTH - 1)
                    num_bits_sent <= 0;
                else
                    num_bits_sent <= num_bits_sent + 1;
            end
            // done transferring data
            if (counter == REAL_PERIOD - 1 && num_bits_sent == 0) begin
                cs <= 1;
                data_valid <= 1;
                data_out <= data_received;
            end
        end
    end
  end
endmodule