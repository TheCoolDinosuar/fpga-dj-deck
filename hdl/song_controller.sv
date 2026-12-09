`default_nettype none

module song_controller (
    input wire clk,
    input wire rst,

    input wire [31:0] song_start_addr, // starting address of the current song
    input wire [31:0] song_end_addr, // ending address (exclusive)
    input wire audio_processing_ready, // ready signal of a downstream module
    input wire sd_ready,
    input wire sd_valid,
    input wire [7:0] sd_dout,
    output logic [31:0] sd_rd_addr, // address to read from the SD card
    output logic start_read, // trigger to start reading

    output logic [15:0] pcm_out
);

    logic [31:0] addr_offset;
    logic block_parity;
    always_ff @(posedge clk) begin
        if (rst) begin
            addr_offset <= 0;
            start_read <= 0;
            block_parity <= 0;
        end else begin
            start_read <= 0;
            if (start_read)
                addr_offset <= addr_offset + 1;
            if (!start_read && sd_ready && (addr_offset < 2 || audio_processing_ready && rd_ptr == 255) && sd_rd_addr < song_end_addr) begin
                start_read <= 1;
                block_parity <= ~block_parity;
            end
        end
    end

    logic [15:0] sd_signal1, sd_signal2;

    // Store the last byte so that we can assemble two of them to form a complete sample
    logic [7:0] old_byte;
    logic second_byte;
    logic [7:0] wr_ptr;
    logic first_buffer_loaded;
    always_ff @(posedge clk) begin
        if (rst) begin
            old_byte <= 0;
            second_byte <= 0;
            wr_ptr <= 0;
            first_buffer_loaded <= 0;
        end else if (sd_valid) begin
            second_byte <= ~second_byte;
            if (!second_byte)
                old_byte <= sd_dout;
            else begin
                wr_ptr <= wr_ptr + 1;
                if (wr_ptr == 255)
                    first_buffer_loaded <= 1;
            end
        end
    end

    // read from bram when we need the next sample
    logic [7:0] rd_ptr;
    always_ff @(posedge clk) begin
        if (rst) begin 
            rd_ptr <= 0;
        end else if (audio_processing_ready && first_buffer_loaded && addr_offset >= 2) begin
            rd_ptr <= rd_ptr + 1;
        end
    end

    // We use two buffers here to enable seamless playback between memory blocks
    // of the SD card.
    // The SD controller will alternate between writing between pcm_buf1 and
    // pcm_buf2, and we mux between them for pcm_out.

    pcm_buffer pcm_buf1(
        .clk(clk),
        .rst(rst),
        .write(sd_valid & second_byte & block_parity),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal1)
    );

    pcm_buffer pcm_buf2(
        .clk(clk),
        .rst(rst),
        .write(sd_valid & second_byte & !block_parity),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal2)
    );

    always_comb begin
        sd_rd_addr = song_start_addr + addr_offset;
        if (first_buffer_loaded && addr_offset >= 2)
            pcm_out = block_parity ? sd_signal2 : sd_signal1;
        else
            pcm_out = 0;
    end
endmodule

`default_nettype wire