# Using the microSD card on the Urbana board

In the SD specification, commands follow a specified 6-byte format, and are sent MSB first. When commands are not actively being sent, COPI should be set to high to send filler bytes.

| Bit position     | 47        | 46               | [45:40]       | [39:8]   | [7:1] | 0       |
| ---------------- | --------- | ---------------- | ------------- | -------- | ----- | ------- |
| **Width (bits)** | 1         | 1                | 6             | 32       | 7     | 1       |
| **Value**        | '0'       | '1'              | x             | x        | x     | '1'     |
| **Description**  | start bit | transmission bit | command index | argument | CRC7  | end bit |

The generator polynomial for CRC7 is x^7 + x^3 + 1. To use the SD card, it must first be initialized. Initialization steps:

1. After power on, the host must send at least 74 DCLK cycles with CS high while the SD card "ramps up." During this initialization, the dclk frequency should be between 100-400kHz.

2. Send CMD0 with CS low. The actual bytes sent are `0x4000_0000_0095`. This sets the SD card to SPI mode. We expect to receive `0x01` from the card in response, indicating that it is in an idle state.

3. Send CMD8 to check that the SD card is functioning properly. The bytes are `0x4800_0001_AA87`. The `1` indicates a given voltage of 2.7-3.6V (the Urbana board supplies 3.3V), and `AA` is an arbitrary check pattern that the card should echo back in its response. We expect to receive the bytes `0x0100_0001_AA` back, as seen in section 7.3.2.6. 

4. (Optional:) Send CMD58 to determine if voltage range is compatible. We do not do this step in this implementation.

5. Repeatedly send CMD55 and ACMD41 to start initialization. The bytes for CMD55 are `0x7700_0000_0065`. It indicates to the card that the next command should be interpreted as an application specific command or ACMD. The bytes for ACMD41 are `0x6940_0000_0077`, the `1` in index 38 of the command indicates the card has high capacity (is SDHC, SDXC, or SDUC). Since we are using an SDXC card, we set this bit to 1. While the SD card is initializing, it will respond with `0x01` indicating it is idle. When it responds with `0x00`, the card has been fully initialized.

Note: CRC verification is set to off by default in SPI mode, and only CMD0 and CMD8 are required to have valid CRCs. These are constant commands, so we don't need a CRC module to compute CRCs at runtime.

Once the SD card is initialized. You can begin reading from the card. The card is divided into 512 byte blocks, and so addresses are by _block_, not by byte. Reading from the SD card is relatively simple. All you need to do is send CMD17 or CMD18 to the SD card. We are going to use CMD17 for now, which is a single block read.

CMD17 begins with the byte `0x51`, followed by 4 bytes which is the address of the block we wish to read, and ends with the CRC7 and end bit. The response format should be a `0x00`, and some variable time later, a byte `0xfe` appears before 512 bytes of data, and then a CRC16 for error correction.