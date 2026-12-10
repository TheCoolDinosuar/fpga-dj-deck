`default_nettype none

module song_controller (
    input wire clk,
    input wire rst,

    input wire [31:0] song_start_addr, // starting address of the current song
    input wire [31:0] song_end_addr, // ending address (exclusive)
    input wire audio_processing_ready, // ready signal of a downstream module
    output logic sd_request, // request to read another block, stays high until sd_grant is asserted
    input wire sd_grant,
    input wire sd_valid,
    input wire [7:0] sd_dout,
    output logic [31:0] sd_rd_addr, // address to read from the SD card

    input wire signed [15:0] scratch_offset,

    output logic [15:0] pcm_out
);

    logic [39:0] combined_addr; // [7:0] is rd_ptr for the 256 bytes // [39:8]

    logic [41:0] afterOffset_addr;
    assign afterOffset_addr = $signed({2'b00, combined_addr}) + scratch_offset;

    logic [31:0] addr_offset;
    assign addr_offset = afterOffset_addr[39:8];
    assign rd_ptr = afterOffset_addr[7:0];
    
    logic loading;
    logic [1:0] current_block;
    logic [1:0] next_block;
    logic [1:0] prev_block;

    logic [3:0] buffer_valid;

    logic current_loaded;
    logic prev_loaded;
    logic next_loaded;
    logic [31:0] loaded_addr [3:0];

    logic [1:0] write_buffer;
    logic [31:0] address_to_load;

    assign current_block = addr_offset[1:0];

    assign prev_block = current_block - 1;

    assign next_block = current_block + 1;

    assign current_loaded = (buffer_valid[current_block]) & (loaded_addr[current_block] == addr_offset);
    assign prev_loaded = buffer_valid[prev_block] & (loaded_addr[prev_block] == addr_offset-1);
    assign next_loaded = buffer_valid[next_block] & (loaded_addr[next_block] == addr_offset+1);

    always_ff @(posedge clk ) begin
        if (rst) begin
            sd_request <= 0;
            write_buffer <= 0;
            address_to_load <= 0;
        end else begin
            if (sd_grant) begin
                sd_request <= 0;
                
            end

            if (!loading & !sd_request) begin
                if (!current_loaded) begin
                    write_buffer <= current_block;
                    sd_request <= 1;
                    address_to_load <= addr_offset;
                end else if (!next_loaded) begin
                    write_buffer <= next_block;
                    sd_request <= 1;
                    address_to_load <= addr_offset+1;
                end else if (!prev_loaded && addr_offset > 0) begin
                    write_buffer <= prev_block;
                    sd_request <= 1;
                    address_to_load <= addr_offset-1;
                end
            end
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            buffer_valid <= 4'b0000;
            loading <= 0;

            for (int i = 0; i < 4; i++) begin
                loaded_addr[i] <= 0;
            end

        end else if (sd_request && sd_grant) begin
            loading <= 1;
            buffer_valid[write_buffer] <= 0;

        end else if (loading && sd_valid && second_byte && wr_ptr == 255) begin
            loading <= 0;
            buffer_valid[write_buffer] <= 1;
            loaded_addr[write_buffer] <= address_to_load;
        end
    end


    logic [15:0] sd_signal1, sd_signal2, sd_signal3, sd_signal4;

    // Store the last byte so that we can assemble two of them to form a complete sample
    logic [7:0] old_byte;
    logic second_byte;
    logic [7:0] wr_ptr;
    always_ff @(posedge clk) begin
        if (rst) begin
            old_byte <= 0;
            second_byte <= 0;
            wr_ptr <= 0;
        end else if (loading && sd_valid) begin
            second_byte <= ~second_byte;
            if (!second_byte)
                old_byte <= sd_dout;
            else begin
                wr_ptr <= wr_ptr + 1;
            end
        end
    end

    // read from bram when we need the next sample
    logic [7:0] rd_ptr;
    always_ff @(posedge clk) begin
        if (rst) begin 
            combined_addr <= 0;
        end else if (audio_processing_ready && current_loaded) begin
            combined_addr <= combined_addr + 1;
        end
    end

    // We use two buffers here to enable seamless playback between memory blocks
    // of the SD card.
    // The SD controller will alternate between writing between pcm_buf1 and
    // pcm_buf2, and we mux between them for pcm_out.

    pcm_buffer pcm_buf1(
        .clk(clk),
        .rst(rst),
        .write(loading & sd_valid & second_byte & write_buffer == 0),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal1)
    );

    pcm_buffer pcm_buf2(
        .clk(clk),
        .rst(rst),
        .write(loading & sd_valid & second_byte & write_buffer == 1),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal2)
    );

    pcm_buffer pcm_buf3(
        .clk(clk),
        .rst(rst),
        .write(loading & sd_valid & second_byte & write_buffer == 2),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal3)
    );

    pcm_buffer pcm_buf4(
        .clk(clk),
        .rst(rst),
        .write(loading & sd_valid & second_byte & write_buffer == 3),
        .w_addr(wr_ptr),
        .sample_in({sd_dout, old_byte}), // little endian
        .r_addr(rd_ptr),
        .sample_out(sd_signal4)
    );

    always_comb begin
        sd_rd_addr = song_start_addr + address_to_load;
        if (current_loaded)
            case (current_block)
                2'b00: pcm_out = sd_signal1;
                2'b01: pcm_out = sd_signal2;
                2'b10: pcm_out = sd_signal3;
                2'b11: pcm_out = sd_signal4;
                default: pcm_out = 0;
            endcase
        else
            pcm_out = 0;
    end
endmodule // song_controller

`default_nettype wire