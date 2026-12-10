# Code Provenance

## ctrl/

### coefficients.mem

### fir_mem.py

### load_batch.py

- `load_batch.py` is a file that is used to load all `*.pcm` files in a folder onto an SD card given by `/dev/diskX` as a command line argument in the form 
```sh
python sw/load_batch.py <song_folder> <disk>
```
- The file is written by Alan, and was completely written from scratch, with help from online documentation for Python functions relating to reading/writing raw bytes.

### load_song.py

- This file is the backend that `load_batch.py` uses to load songs to the SD, and is called for each song in a folder we wish to load onto the SD card. Its use is
```sh
python ctrl/load_song.py <song_file> <disk> <address>
```
- The file is written by Alan from scratch, with help from online resources to learn about the `dd` command to read and write onto an SD card.

### ratios.mem

### resample_coef.py

### save_wav.py

### send_save_wave.py

### send_wav.py

### test_ports.py

## hdl/

### pcm_buffer.sv

- The `pcm_buffer` module is essentially a wrapper for a BRAM instantiation used to store 256 16-bit PCM samples, the exact number obtained from one read command of the SD. Two BRAMs are used per `song_controller` module so that the PCM stream alternates seamlessly between the SD block transitions without having to wait for an SD read.
- This file is written by Alan, but is essentially just a single instantiation of the `xilinx_true_dual_port_read_first_2_clock_ram` from class. Lab source code was referenced to understand the wiring for the module.

### seven_segment_controller.sv

- The `seven_segment_controller` is exactly the one borrowed from lab 1. It is used mainly for debugging.
- The code was written by Alan from lab 1.

### song_controller.sv

- The `song_controller` module abstracts all the interfacing logic between the `sd_controller` and the rest of the audio processing pipeline. Given an SD address, it will send read requests to the SD card and stream the 512 bytes it receives into two `pcm_buffer`s which are essentially BRAM, and outputs PCM samples from these BRAMs.
- The code was written by Alan and Eric from scratch.

### top_level.sv

- WRITE LATER

### xilinx_true_dual_port_read_first_2_clock_ram.v

- This is the dual port BRAM from class. It is used for BRAM instantiation in the `song_controller`.
- It is taken straight from lab source code with no modifications.

### audio/

#### audioPipeline.sv

#### bandEqualizer.sv

#### counter.sv

#### downsampler.sv

#### evt_counter.sv

#### fir.sv

#### iir_echo.sv

#### resampler.sv

#### twoTrack.sv

#### uart_receive.sv

#### uart_transmit.sv

#### upsampler.sv

#### xilinx_single_port_ram_read_first.v

### audio_output/

#### i2s_controller.sv

- This is the I2S controller used to send signals to the DAC. Since we use only mono audio, it duplicates the left and right channels.
- The file is written from scratch by Alan. The Wikipedia page for the I2S protocol was used to understand the protocol.

#### square_wave_gen.sv

- This is a module which generates a 440Hz square wave. It is used in debugging to make sure basic audio playback is functional.
- The file was written from scratch by Alan.

### rotary_decoders/

#### debouncer.sv

#### rotary_decoder.sv

#### rotary_velocity_decoder.sv

### sd/

#### README.md

- The README explains the initialization and data transfer procedure for communicating with an SD card using the SPI protocol, used as a reference for writing the `sd_controller` module.
- The file is written completely from scratch by Alan. The main resource used was sections 3 and 7 of the [SD Physical Layer Simplified Specification](https://www.sdcard.org/downloads/pls/pdf/?p=Part1_Physical_Layer_Simplified_Specification_Ver9.10.jpg&f=Part1PhysicalLayerSimplifiedSpecificationVer9.10Fin_20231201.pdf&e=EN_SS9_1).

#### sd_arbiter.sv

- The `sd_arbiter` module is an arbiter which handles read requests from two `song_controller` modules, one for each of two tracks simultaneously playing. It is used to determine which request to forward to the `sd_controller` and which `song_controller` to wire the output to.
- The file is written from scratch by Alan and Eric.

#### sd_controller.sv

- The `sd_controller` module implements the relevant portions of the SD SPI protocol for the project, which includes initialization and reading a single block at a time. It is used to abstract the specific SPI commands used for reading, as well as automatically starting the initialization procedure on reset.
- The file is written from scratch by Alan, referencing the SD specification and the `README.md`.

#### spi_controller.sv

- The `spi_controller` is the interface between the `sd_controller` and the SPI interface on the Urbana board, and implements the SPI protocol to send and receive bytes to and from the SD card.
- The file is written by Alan based on the lab 2 code, but is extended to accommodate the needs of the SD specification, including multiple data clock periods and decoupled DCLK and CS signals.

### top_level_experimental/

- This folder contains `top_level` modules used during the development process to debug and show proof of end-to-end functionality of specific portions of the project.

#### i2s_demonstration.sv

- This is a demonstration of the I2S controller. It plays a 440Hz square wave concert A through the DAC.
- Written by Alan from scratch.

#### sd_card_test.sv

- This is a demonstration of the SD controller. Block 0 was written with repeating copies of `0xDEADBEEF`, and the seven segment display reports the correctly read value from the SD card.
- Written by Alan from scratch.

#### single_track_sd_to_dac_pipeline.sv

- This is a demonstration of the SD to DAC pipeline. It plays out an entire song loaded at address `0` on the SD.
- Written by Alan from scratch.

## sim/

### audioPipelineTest.py

### bandEqualizerTest.py

### downSamplerTest.py

### firTest.py

### iirTest.py

### resamplerTest.py

### rotaryDecoderTest.py

### rotaryDecoderVelocityTest.py

### test_i2s_controller.py

- Testbench for the I2S controller.
- Written by Alan.

### test_sd_controller.py

- Testbench for the SD controller.
- Written by Alan with reference to the SD specification.

### test_spi_controller.py

- Testbench for the SPI controller.
- Written by Alan.

### test_square_wave.py

- Testbench for the squarewave generator.
- Written by Alan.

### twoTrackTest.py

### upSamplerTest.py

## xdc/

### top_level.xdc

- XDC file for the project. Sets constraints for PMOD pins, seven segment display, buttons, LEDs, and switches.
- Uses the XDC file used in all the labs and modified by Eric and Alan.

## build.tcl

- This is the `build.tcl` file for the project.
- Modified from the class `build.tcl` to recursively read the `hdl/` directory by Alan and Eric.