module counter(     input wire clk,
                    input wire rst,
                    input wire [31:0] period,
                    output logic [31:0] count
              );

    //your code here
  logic [31:0] next;
  always_ff @(posedge clk) begin
    next = count + 1;
    if (next >= period) begin
      next = 0;
    end else if (rst == 1) begin
      next = 0;
    end else begin
    end
    count <= next;
  end 
endmodule
