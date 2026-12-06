import subprocess as sp
import sys

def load_song(song_file, disk, address):
    """ Load a song from a file and write it to the specified disk. """
    # Pads the song file to be a multiple of 512 bytes.
    if not song_file.endswith(".pcm"):
        raise ValueError("Song file must be a .pcm file")
    data = open(song_file, "rb").read()
    data += bytes((-len(data)) % 512)

    new_file_name = f"{song_file[:-4]}_padded.pcm"
    with open(new_file_name, "wb") as f:
        f.write(data)

    # Unmount the disk, write the song data to it, and then eject it.
    sp.run(f"diskutil unmountDisk {disk}", shell=True)
    sp.run(f"sudo dd if={new_file_name} of={disk} bs=512 seek={address} conv=notrunc", shell=True)
    sp.run(f"diskutil eject {disk}", shell=True)
    print(f"Song loaded to {disk} at address {address}. Song ends at address {address + len(data) // 512}.")
    sp.run(f"rm {new_file_name}", shell=True)

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python load_song.py <song_file> <disk> <address>")
        sys.exit(1)

    song_file = sys.argv[1]
    disk = sys.argv[2]
    address = sys.argv[3] if len(sys.argv) > 3 else 0
    load_song(song_file, disk, int(address))