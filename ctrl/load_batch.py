import os
import struct
import subprocess as sp
import sys

from load_song import BLOCK_SIZE, diskutil_device, load_song

ENTRY_SIZE = 9  # 1 byte song ID + 4 byte start + 4 byte exclusive end
MAX_SONGS = BLOCK_SIZE // ENTRY_SIZE


def load_batch(song_folder, disk):
    """ Write all PCM files contiguously starting at SD block 1. """
    song_mapping = {}
    address_offset = 1  # Block 0 is reserved for the song table

    songs = sorted(name for name in os.listdir(song_folder)
                   if name.lower().endswith(".pcm") and
                   os.path.isfile(os.path.join(song_folder, name)))
    if len(songs) > MAX_SONGS:
        raise ValueError(f"At most {MAX_SONGS} songs fit in one mapping block")

    for song_id, filename in enumerate(songs):
        song_file = os.path.join(song_folder, filename)
        start, end = load_song(song_file, disk, address_offset)
        song_mapping[filename] = (song_id, start, end)
        address_offset = end

    return song_mapping

def save_song_mapping(song_mapping, output_file):
    """ Save the table of song IDs and addresses to a human-readable file. """
    with open(output_file, "w") as f:
        for filename, (song_id, start, end) in song_mapping.items():
            f.write(f"{song_id}: {filename}: {start} - {end} (exclusive)\n")

def save_song_mapping_bin(song_mapping, output_file):
    """
    Write the table to block 0 in the SD. Each entry is 72 bytes long in the form
    [song ID:8][start:32][end:32]
    Both 32 bit addresses are little endian SD block addresses.
    """
    table = bytearray()
    for song_id, start, end in song_mapping.values():
        table.extend(struct.pack("<BII", song_id, start, end))
    if len(table) > BLOCK_SIZE:
        raise ValueError("Song mapping exceeds one SD block")
    table.extend(b"\xFF" * (BLOCK_SIZE - len(table)))

    with open(output_file, "wb") as f:
        f.write(table)


def write_mapping_to_sd(mapping_file, disk):
    """Write the 512-byte song table to SD block 0."""
    sp.run([
        "sudo", "dd",
        f"if={mapping_file}",
        f"of={disk}",
        f"bs={BLOCK_SIZE}",
        "seek=0",
        "count=1",
        "conv=notrunc",
    ], check=True)

    actual = sp.run([
        "sudo", "dd",
        f"if={disk}",
        f"bs={BLOCK_SIZE}",
        "skip=0",
        "count=1",
    ], check=True, capture_output=True).stdout
    with open(mapping_file, "rb") as f:
        expected = f.read()
    if actual != expected:
        raise RuntimeError("Song table readback does not match song_mapping.bin")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python3 load_batch.py <song_folder> <disk>")
        sys.exit(1)

    song_folder, disk = sys.argv[1:]
    device = diskutil_device(disk)

    sp.run(["diskutil", "unmountDisk", device], check=True)
    try:
        song_mapping = load_batch(song_folder, disk)
        save_song_mapping(song_mapping, "song_mapping.txt")
        save_song_mapping_bin(song_mapping, "song_mapping.bin")
        write_mapping_to_sd("song_mapping.bin", disk)
        print(f"Loaded {len(song_mapping)} songs; song table verified at SD block 0.")
    finally:
        sp.run(["diskutil", "eject", device], check=True)