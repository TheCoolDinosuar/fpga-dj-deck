`timescale 1ns / 1ps
`default_nettype none

module uart_transmit
  #(
    parameter INPUT_CLOCK_FREQ = 100_000_000,
    parameter BAUD_RATE = 9600
    )
   (
    input wire 	     clk,
    input wire 	     rst,
    input wire [7:0] din,
    input wire 	     trigger,
    output logic     busy,
    output logic     dout
    );

   // TODO: module to transmit on UART

  logic working;
  logic [7:0] data;
  logic [4:0] bits_sent;
  logic finished;

  localparam integer clockCycle = $ceil(INPUT_CLOCK_FREQ/BAUD_RATE);
  localparam clockBits = $clog2(clockCycle);
  logic [clockBits:0] clockCounter;

  always_ff @( posedge clk ) begin
    if(rst) begin
      clockCounter <= 0;
      working <= 0;
      data <= 0;
      busy <= 0;
      dout <= 1;
      bits_sent <= 0;
    end else begin
      if(trigger & ~working) begin
        working <= 1;
        data <= din;
        clockCounter <= 0;
        dout <= 0;
        busy <= 1;
        bits_sent <= 0;
      end
      
      if (working) begin
        clockCounter <= clockCounter + 1;
        if(clockCounter == clockCycle-1) begin
          clockCounter <= 0;
          if (bits_sent == 8) begin
            dout <= 1;
            bits_sent <= bits_sent + 1;
          end else if (bits_sent == 9) begin
            busy <= 0;
            working <= 0;
            bits_sent <= 0;
          end else begin

            dout <= data[0];
            bits_sent <= bits_sent + 1;
            data <= {1'b0, data[7:1]};
          end          
        end
    end


    end
  end
endmodule // uart_transmit

`default_nettype wire
