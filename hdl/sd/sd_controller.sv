`default_nettype none

module sd_controller(
    input wire clk,
    input wire rst,

    // SPI peripherals
    output logic copi,
    input wire cipo,
    output logic dclk,
    output logic cs,

    // I/O for read commands
    input wire [31:0] address,
    input wire write_trigger,
    output logic [7:0] data_out, // outputs one byte at a time
    output logic data_valid,
    output logic [9:0] byte_counter, // which byte of the block we're on
    output logic ready, // ready means ready to take a new request, write_trigger is ignored if not ready

    // debug signals
    output logic in_powerup,
    output logic in_cmd0,
    output logic in_cmd8,
    output logic in_cmd55,
    output logic in_acmd41,
    output logic in_ready,
    output logic in_reading,
    output logic in_receiving,
    output logic [39:0] cmd8_response,
    output logic [31:0] read_latency
);

    localparam logic [47:0] CMD0_BYTES = 48'h40_00_00_00_00_95;
    localparam logic [47:0] CMD8_BYTES = 48'h48_00_00_01_AA_87;
    localparam logic [39:0] CMD8_RESPONSE = 40'h01_00_00_01_AA;
    localparam logic [47:0] CMD55_BYTES = 48'h77_00_00_00_00_65;
    localparam logic [47:0] ACMD41_BYTES = 48'h69_40_00_00_00_77;
    
    logic syncing; // tells whether we are in state POWERUP
    logic byte_ready;
    logic [7:0] byte_received;
    logic [39:0] last_five_bytes_received;
    logic [6:0] powerup_counter; // count 80 dclk cycles
    logic [9:0] block_counter; // count number of bytes of a block received so far
    logic [7:0] dclk_counter;

    enum {POWERUP, CMD0, CMD8, CMD55, ACMD41, READY, READING, RECEIVING} state;
    assign in_powerup = state == POWERUP;
    assign in_cmd0 = state == CMD0;
    assign in_cmd8 = state == CMD8;
    assign in_cmd55 = state == CMD55;
    assign in_acmd41 = state == ACMD41;
    assign in_ready = state == READY;
    assign in_reading = state == READING;
    assign in_receiving = state == RECEIVING;

    assign byte_counter = block_counter;

    logic dclk_en;
    logic cs_in;
    logic [47:0] cmd;
    logic trigger;

    // We run the SD at 25MHz (the maximum according to the SD specification)
    spi_con #(
        .DATA_CLK_PERIOD(4),
        .CMD_WIDTH(48),
        .DATA_WIDTH(8)) 
    sd_spi(
        .clk(clk),
        .rst(rst),
        .cs_in(cs_in),
        .dclk_en(dclk_en),
        .syncing(syncing),
        .data_in(cmd),
        .trigger(trigger),
        .data_out(byte_received),
        .data_valid(byte_ready),

        .copi(copi),
        .cipo(cipo),
        .dclk(dclk),
        .cs(cs)
    );
    
    always_ff @(posedge clk) begin
        if (rst) begin
            powerup_counter <= 0;
            state <= POWERUP;
            dclk_en <= 1;
            syncing <= 1;
            dclk_counter <= 0;
            cs_in <= 1;
            cmd <= 48'hFFFFFF;
            trigger <= 0;
            last_five_bytes_received <= 0;
            block_counter <= 0;
            ready <= 0;
            data_out <= 0;
            read_latency <= 0;
            data_valid <= 0;
        end else begin
            trigger <= 0;
            data_valid <= 0;
            case (state)
            POWERUP: begin
                cs_in <= 1;
                if (powerup_counter == 79 && dclk_counter == 249) begin // count to 80 DCLK cycles
                    state <= CMD0;
                    trigger <= 1;
                    cmd <= CMD0_BYTES;
                    dclk_en <= 0; // introduce a one-cycle delay in dclk
                    syncing <= 0;
                end else begin
                    if (dclk_counter == 249) begin
                        dclk_counter <= 0;
                        powerup_counter <= powerup_counter + 1;
                    end else
                        dclk_counter <= dclk_counter + 1;
                end
            end
            CMD0: begin
                cs_in <= 0;
                dclk_en <= 1;
                if (byte_ready && byte_received == 8'h01) begin
                    state <= CMD8;
                    trigger <= 1;
                    cmd <= CMD8_BYTES;
                    dclk_en <= 0;
                end
            end
            CMD8: begin
                dclk_en <= 1;
                cmd8_response <= last_five_bytes_received;
                if (byte_ready) begin
                    last_five_bytes_received <= (last_five_bytes_received << 8) + byte_received;
                end
                if (byte_ready && last_five_bytes_received == CMD8_RESPONSE) begin
                    state <= CMD55;
                    trigger <= 1;
                    cmd <= CMD55_BYTES;
                    dclk_en <= 0;
                end
            end
            CMD55: begin
                dclk_en <= 1;
                if (byte_ready && byte_received == 8'h01) begin
                    state <= ACMD41;
                    trigger <= 1;
                    cmd <= ACMD41_BYTES;
                    dclk_en <= 0;
                end
            end
            ACMD41: begin
                dclk_en <= 1;
                if (byte_ready) begin
                    if (byte_received == 8'h01) begin
                        state <= CMD55;
                        trigger <= 1;
                        cmd <= CMD55_BYTES;
                        dclk_en <= 0;
                    end else if (byte_received == 8'h00) begin
                        state <= READY;
                        dclk_en <= 0;
                        cs_in <= 1;
                        ready <= 1;
                    end
                end
            end
            READY: begin
                if (write_trigger && ready) begin
                    state <= READING;
                    trigger <= 1;
                    cs_in <= 0;
                    cmd <= {8'h51, address, 8'h01}; // format of CMD17
                    dclk_en <= 0;
                    ready <= 0;
                    read_latency <= 0;
                end
            end
            READING: begin
                dclk_en <= 1;
                read_latency <= read_latency + 1;
                if (byte_ready && byte_received == 8'hFE)
                    state <= RECEIVING;
            end
            RECEIVING: begin
                data_valid <= 0;
                if (byte_ready) begin
                    if (block_counter < 512) begin
                        data_out <= byte_received;
                        data_valid <= 1;
                    end
                    if (block_counter == 513) begin
                        state <= READY;
                        block_counter <= 0;
                        ready <= 1;
                        cs_in <= 1;
                        dclk_en <= 0;
                    end else
                        block_counter <= block_counter + 1;
                end
            end
            endcase
        end
    end

endmodule // sd_controller

`default_nettype wire