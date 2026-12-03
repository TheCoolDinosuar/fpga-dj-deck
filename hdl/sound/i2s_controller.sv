`default_nettype none

// The I2S protocol is the communication protocol commonly used for transmitting
// audio data. The DAC we have (Adafruit UDA1334A) uses I2S, so we implement
// this behavior here.

// We use mono audio for simplicity, so the same sample value is used for both
// sides of WS.

module i2s_controller(
    input wire clk,
    input wire rst,
    input wire [15:0] sample,
    output logic ready,

    output logic bclk,
    output logic ws,
    output logic sd
);

    // At 44.1kHz 16 bit stereo, our bit clock needs a frequency of
    // 44.1kHz * 16 * 2 = 1.4112MHz.
    // We approximate this with 70 cycles of 100MHz.
    localparam PERIOD = 70;
    localparam HALF_PERIOD = 35;
    localparam WS_PERIOD = 32; // 2 * 16 bits/sample
    localparam WS_HALF_PERIOD = 16; // 2 * 16 bits/sample

    logic [6:0] bclk_counter;
    logic [4:0] ws_counter;
    logic [31:0] data_to_send;

    always_ff @(posedge clk) begin
        if (rst) begin
            bclk_counter <= 0;
            ws_counter <= 0;
            data_to_send <= 0;
            ready <= 1;
        end else begin
            if (bclk_counter == PERIOD - 1)
                bclk_counter <= 0;
            else
                bclk_counter <= bclk_counter + 1;

            if (ready) begin
                data_to_send <= {sample, sample}; // duplicate sample for both L/R channels
                ready <= 0;
            end else if (bclk_counter == PERIOD - 1) begin
                if (ws_counter == WS_PERIOD - 1) begin
                    ws_counter <= 0;
                    ready <= 1;
                end else
                    ws_counter <= ws_counter + 1;
                data_to_send <= data_to_send << 1;
            end
        end
    end

    always_comb begin
        if (bclk_counter < HALF_PERIOD)
            bclk = 0;
        else
            bclk = 1;
        if (ws_counter < WS_HALF_PERIOD - 1 || ws_counter == WS_PERIOD - 1)
            ws = 0;
        else
            ws = 1;
        sd = ready ? 0 : data_to_send[31];
    end

endmodule // i2s_controller

`default_nettype wire