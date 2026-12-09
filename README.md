# DJ Deck FPGA Project

The DJ Deck reads raw PCM data from a microSD card and streams it through an
audio pipeline to be processed and eventually played physically through a DAC.
You can convert mp3 files to 16-bit signed, little-endian 44.1kHz mono PCM with
the FFmpeg command
```sh
ffmpeg -i song.mp3 -f s16le -acodec pcm_s16le -ar 44100 -ac 1 song.pcm
```

## Loading music onto the microSD card

SD cards are addressed in blocks of 512 bytes. PCM files are just raw bytes of
sound, so they can be written directly to the SD card.

To load a song to the SD, with the SD card connected to the computer, run 
```sh
diskutil list
```
and determine which `/dev/` your SD card is. For example, let's say our SD card
is `/dev/disk6`. Then, run 
```sh
python sw/load_song.py <song_file> <disk> <address>
```
which will unmount `disk`, write `song_file` to the SD at `address` (default
`0`), and then eject the disk. In our example, we would run `python
sw/load_song.py song.pcm /dev/disk6 0` to write `song.pcm` to address `0`.

Alternatively, you can batch load songs using
```sh
python sw/load_batch.py <song_folder> <disk> <address>
```
which will load all `.pcm` files in `song_folder` onto `disk` in a contiguous block,
starting at `address`. The starting addresses of each individual song are stored
in a table at address `0`, and are returned so that the FPGA knows where all the
songs on the SD and can load them.

## Implementation Details

The read latency of the SD card is around .0005 seconds, much smaller than the
threshold determined for pre-filling DDR3 buffers to be useful. Therefore, we
stream audio samples straight from SD to the audio processing pipeline.