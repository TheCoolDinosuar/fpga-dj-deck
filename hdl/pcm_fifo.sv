`default_nettype none

module pcm_fifo #(
    parameter SAMPLE_WIDTH = 16,
    parameter FIFO_DEPTH = 512
)(
    input wire clk,
    input wire rst,

    input wire write,
    input wire [SAMPLE_WIDTH-1:0] sample_in,
    output logic full,

    input wire read,
    output logic [SAMPLE_WIDTH-1:0] sample_out,
    output logic empty
);

    localparam PTR_SIZE = $clog2(FIFO_DEPTH);
    localparam COUNT_SIZE = $clog2(FIFO_DEPTH + 1);

    logic [PTR_SIZE-1:0] write_ptr;
    logic [PTR_SIZE-1:0] read_ptr;
    logic [COUNT_SIZE-1:0] count;

    logic write_enable;
    logic read_enable;

    assign full = (count == FIFO_DEPTH);
    assign empty = (count == 0);

    assign write_enable = write && !full;
    assign read_enable = read && !empty;

    always_ff @(posedge clk) begin
        if (rst) begin
            write_ptr <= 0;
            read_ptr <= 0;
            count <= 0;
        end else begin
            if (write_enable) begin
                if (write_ptr == FIFO_DEPTH - 1)
                    write_ptr <= 0;
                else
                    write_ptr <= write_ptr + 1;
            end

            if (read_enable) begin
                if (read_ptr == FIFO_DEPTH - 1)
                    read_ptr <= 0;
                else
                    read_ptr <= read_ptr + 1;
            end

            case ({write_enable, read_enable})
            2'b10: count <= count + 1;
            2'b01: count <= count - 1;
            default: count <= count;
            endcase
        end
    end

    xilinx_true_dual_port_read_first_2_clock_ram #(
        .RAM_WIDTH(SAMPLE_WIDTH),
        .RAM_DEPTH(FIFO_DEPTH)
    ) pcm_bram(
        // PORT A: 
        .addra(read_ptr),
        .dina(0),
        .clka(clk),
        .wea(1'b0),
        .ena(1'b1),
        .rsta(rst),
        .regcea(1'b1),
        .douta(sample_out),

        // PORT B: 
        .addrb(write_ptr),
        .dinb(sample_in),
        .clkb(clk),
        .web(write_enable),
        .enb(1'b1),
        .rstb(rst),
        .regceb(1'b1),
        .doutb()
    );

endmodule

`default_nettype wire