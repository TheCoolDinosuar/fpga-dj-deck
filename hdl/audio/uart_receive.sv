`timescale 1ns / 1ps
`default_nettype none
 
module uart_receive
  #(
    parameter INPUT_CLOCK_FREQ = 100_000_000,
    parameter BAUD_RATE = 9600
    )
   (
    input wire 	       clk,
    input wire 	       rst,
    input wire 	       din,
    output logic       dout_valid,
    output logic [7:0] dout
    );
 
  typedef enum {
    IDLE = 0,
    // TODO: define the rest of the states your receiver needs to operate
    START = 1,
    DATA = 2, 
    STOP = 3,
    TRANSMIT = 4
  } uart_state;
 
  // note: for the online checker, don't rename this variable
  uart_state state;
 
    // TODO: module to read UART rx wire
    logic [4:0] num_recieved;
    logic [7:0] bits_recieved;
    localparam integer clockCycle = $ceil(INPUT_CLOCK_FREQ/BAUD_RATE);
    localparam integer middle = $ceil(clockCycle/2) - 1;
    localparam integer clockBits = $clog2(clockCycle);
    logic [clockBits:0] clockCounter;

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            num_recieved <= 0;
            bits_recieved <= 0;
            clockCounter <= 0;
        end  else begin
            if (state == IDLE) begin
                dout_valid <= 0;
                if (~din) begin
                    state <= START;
                    clockCounter <= 0;
                end else begin
                    num_recieved <= 0;
                    bits_recieved <= 0;
                    clockCounter <= 0;
                end

            end else if (state == TRANSMIT) begin
                dout <=bits_recieved;
                dout_valid <= 1;
                state <= IDLE;
            end else begin
                if (clockCounter == clockCycle -1) begin
                    clockCounter <= 0;
                end else begin
                    clockCounter <= clockCounter + 1;
                end
                if (state == START) begin
                    if (din) begin
                        state <= IDLE;
                    end
                end 

                //When the clockcoutner gets to the middle
                if(clockCounter == middle) begin
                    // First check START state
                    if (state == START) begin
                        //If din is high then it was error go to idle

                        //if din is low then its chill and we go to DATA
                        if (din) begin
                            state <= IDLE;
                        end else begin
                            state <= DATA;
                        end
                    end

                    if (state == DATA) begin
                        // If we've already colelcted 7 bits, then this is the last one and we should move to STOP
                        if (num_recieved == 7) begin
                            state <= STOP;
                        end

                        bits_recieved <= {din, bits_recieved[7:1]};
                        num_recieved <= num_recieved + 1;
                    end

                    if (state == STOP) begin
                        if (din) begin
                            state <= TRANSMIT;
                        end else begin
                            state <= IDLE;
                        end
                    end

                end
            end
            



        end
        

    end


 
endmodule // uart_receive
 
`default_nettype wire