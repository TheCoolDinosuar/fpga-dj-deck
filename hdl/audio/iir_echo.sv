`default_nettype none
module iir_echo (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);
  typedef enum {
    WAITING = 0,
    // TODO: define the rest of the states your receiver needs to operate
    READING = 1,
    SENDING = 2
  } handshake_state;
 
  // note: for the online checker, don't rename this variable
  handshake_state state;



  parameter BRAM_WIDTH = 16;
  parameter BRAM_DEPTH = 8820; // 200 ms at 44.1 kHz
  parameter ADDR_WIDTH = $clog2(BRAM_DEPTH);

  // only using port a for reads: we only use dout
  logic [ADDR_WIDTH-1:0]     addra;

  // only using port b for writes: we only use din
  logic [BRAM_WIDTH-1:0]     dinb;
  logic [ADDR_WIDTH-1:0]     addrb;

  logic signed [15:0] stored_pcm;
  logic signed [15:0] offset_pcm;
  logic [2:0] count;
  logic write_enable;
  
  always_ff @(posedge clk ) begin
    if (rst) begin
      addra <= 1;
      addrb <= 0;
      state <= WAITING;
      stored_pcm <= 0;
      data_read_backward <= 0;
      data_valid_out <= 0;
      write_enable <= 0;
      pcm_out <= 0;
    end else begin
      if (state == WAITING) begin
        write_enable <= 0;
        data_valid_out <= 0;
        if (data_valid_in) begin
          stored_pcm <= pcm_data;
          data_read_backward <= 1;
          state <= READING;
          count <= 0;
        end
      end else if (state == READING) begin 
        data_read_backward <= 0;
        if (count > 3) begin
          state <= SENDING;
          data_valid_out <= 1;
          pcm_out <= stored_pcm + (offset_pcm>>>1);
          dinb <= stored_pcm + (offset_pcm>>>1);
          addrb <= (addrb == BRAM_DEPTH - 1) ? 0 : addrb + 1;
          addra <= (addra == BRAM_DEPTH - 1) ? 0 : addra + 1;
          write_enable <= 1;
        end else begin
          count <= count + 1;
        end
        
      end else if (state == SENDING) begin
        write_enable <= 0;
        if (data_read_forward) begin
          
          data_valid_out <= 0;
          state <= WAITING;
        end
      end

    end
  end




    xilinx_true_dual_port_read_first_2_clock_ram
    #(  .RAM_WIDTH(BRAM_WIDTH),
        .RAM_DEPTH(BRAM_DEPTH)
    ) iir_bram(
        // PORT A:
        .addra(addra),
        .dina(0), // we only use port A for reads!
        .clka(clk),
        .wea(1'b0), // read only
        .ena(1'b1),
        .rsta(rst),
        .regcea(1'b1),
        .douta(offset_pcm),
        // PORT B:
        .addrb(addrb),
        .dinb(dinb),
        .clkb(clk),
        .web(write_enable), // write always
        .enb(1'b1),
        .rstb(rst),
        .regceb(1'b1),
        .doutb() // we only use port B for writes!
    );
  


endmodule

`default_nettype wire
