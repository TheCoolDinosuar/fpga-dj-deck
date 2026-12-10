import os
import subprocess as sp
import sys

BLOCK_SIZE = 512

def load_song(song_file, disk, address):
    """Write a PCM file to raw SD blocks. return (start, exclusive end)."""
    if not song_file.endswith(".pcm"):
        raise ValueError("Song file must be a .pcm file")
    if address < 0:
        raise ValueError("Address must be nonnegative")

    file_size = os.path.getsize(song_file)
    num_blocks = (file_size + BLOCK_SIZE - 1) // BLOCK_SIZE

    sp.run([
        "sudo", "dd",
        f"if={song_file}",
        f"of={disk}",
        f"bs={BLOCK_SIZE}",
        f"seek={address}",
        "conv=notrunc,sync",
    ], check=True)

    end_address = address + num_blocks
    print(f"Loaded {song_file}: blocks {address} to {end_address} (exclusive)")
    return address, end_address

def diskutil_device(disk):
    """Convert /dev/rdisk6 to /dev/disk6 for diskutil."""
    return disk.replace("/dev/rdisk", "/dev/disk", 1)

if __name__ == "__main__":
    if len(sys.argv) not in (3, 4):
        print("Usage: python3 load_song.py <song_file> <disk> [address]")
        sys.exit(1)

    song_file = sys.argv[1]
    disk = sys.argv[2]
    address = int(sys.argv[3]) if len(sys.argv) == 4 else 0

    sp.run(["diskutil", "unmountDisk", diskutil_device(disk)], check=True)
    try:
        load_song(song_file, disk, address)
    finally:
        sp.run(["diskutil", "eject", diskutil_device(disk)], check=True)