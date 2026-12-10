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
python ctrl/load_song.py <song_file> <disk> <address>
```
which will unmount `disk`, write `song_file` to the SD at `address` (default
`0`), and then eject the disk. In our example, we would run `python
sw/load_song.py song.pcm /dev/disk6 0` to write `song.pcm` to address `0`.

For our project, we implement a simple filesystem based on loading songs in a
single contiguous block, with start, cue points, and end points loaded in a
table that gets interpreted at startup time. Cue points are given as offsets
relative to the start of the song. To load songs in this format, use
```sh
python ctrl/load_batch.py <song_folder> <disk> [--cues "song.pcm:offset0,offset1,offset2,offset3"]
```
which will load all `.pcm` files in `song_folder` onto `disk` in a contiguous block
starting at address `1`. The starting addresses of each individual song are stored
in a table at address `0`, and are returned so that the FPGA knows where all the
songs on the SD and can load them. As an example, a usage could look like:
```sh
python3 load_batch.py ./songs /dev/rdisk6 \
    --cues "home.pcm:0,1000,2000,3000" \
    --cues "sense.pcm:500,1000"
```
Cue points not given will default to `0` (the start of the song).

## Using the DJ board

The DJ board uses many rotary decoders, buttons, and switches to adjust the effects and control play back of the two tracks.

- `btn[0]`: sys_rst
- `btn[1]`: toggle echo/reverb on current selected track
- `btn[2]`: go to currently selected cue point
- `btn[3]`: clear current splice
- `sw[0]`: selects track to edit for audio effects, scratching through with the main rotary decoder, and cue point/looping. `1` for track 1, `0` for track 2
- `sw[3:1]`: selects song ID of track 1
- `sw[6:4]`: selects song ID of track 2
- `sw[7]`: pause/resume track 1
- `sw[8]`: pause/resume track 2
- `sw[10:9]`: selects cue point
- `sw[11]`: at the rising edge, captures current location in track to be the start of a splice
- `sw[12]`: at the rising edge, captures current location in track to be the end of a splice
- `sw[13]`: enable looping of the splice
- `sw[15]`: change audio to square wave (for debugging)

## Implementation Details

The read latency of the SD card is around .0005 seconds, much smaller than the
threshold determined for pre-filling DDR3 buffers to be useful. Therefore, we
stream audio samples straight from SD to the audio processing pipeline.