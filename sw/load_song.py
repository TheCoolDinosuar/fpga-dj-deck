import subprocess as sp
import sys
import os

def load_song(song_file, disk, address):
    """ Load a song from a file and write it to the specified disk. """
    # Pads the song file to be a multiple of 512 bytes.
    if not song_file.endswith(".pcm"):
        raise ValueError("Song file must be a .pcm file")
    needs_padding = (os.path.getsize(song_file) % 512) != 0
    new_file_name = f"{song_file[:-4]}_padded.pcm"
    if needs_padding:
        print(f"Padding {song_file} to be a multiple of 512 bytes.")
        data = open(song_file, "rb").read()
        data += bytes((-len(data)) % 512)

        with open(new_file_name, "wb") as f:
            f.write(data)

    file_name = new_file_name if needs_padding else song_file
    data = open(file_name, "rb").read()

    # Unmount the disk, write the song data to it, and then eject it.
    sp.run(f"sudo diskutil unmountDisk {disk}", shell=True)
    sp.run(f"sudo dd if={file_name} of={disk} bs=512 seek={address} conv=notrunc", shell=True)
    sp.run(f"sudo diskutil eject {disk}", shell=True)
    print(f"Song loaded to {disk} at address {address}. Song ends at address {address + len(data) // 512}.")
    if needs_padding:
        sp.run(f"rm {new_file_name}", shell=True)

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python load_song.py <song_file> <disk> <address>")
        sys.exit(1)

    song_file = sys.argv[1]
    disk = sys.argv[2]
    address = sys.argv[3] if len(sys.argv) > 3 else 0
    load_song(song_file, disk, int(address))