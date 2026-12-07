import serial
import wave
import threading
import sys

SERIAL_PORT_NAME = "/dev/cu.usbserial-88740424013C1"
BAUD_RATE = 115200
SAMPLE_RATE = 8000
RECORD_SECONDS = 5


def receive_wav(ser):
    print("Recording audio...")

    ypoints = bytearray()

    for i in range(SAMPLE_RATE * RECORD_SECONDS):
        ypoints.extend(ser.read(1))

        if (i + 1) % SAMPLE_RATE == 0:
            print(f"{(i + 1) / SAMPLE_RATE} seconds recorded")

    with wave.open("output.wav", "wb") as wf:
        wf.setframerate(SAMPLE_RATE)
        wf.setnchannels(1)
        wf.setsampwidth(1)
        wf.writeframes(ypoints)

    print("Recording saved to output.wav")


def send_wav(ser, filename):
    with wave.open(filename, "rb") as wav_file:
        assert wav_file.getnchannels() == 1
        assert wav_file.getsampwidth() == 1
        assert wav_file.getframerate() == SAMPLE_RATE

        nframes = wav_file.getnframes()
        frames = wav_file.readframes(nframes)

        print(f"Sending {filename}...")

        for i in range(nframes):
            ser.write(frames[i:i+1])

        print(f"WAV file sent. {nframes} bytes sent")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 audio.py <filename>")
        exit()

    filename = sys.argv[1]

    with serial.Serial(SERIAL_PORT_NAME, BAUD_RATE) as ser:
        print("Serial port initialized")

        read_thread = threading.Thread(
            target=receive_wav,
            args=(ser,)
        )

        write_thread = threading.Thread(
            target=send_wav,
            args=(ser, filename)
        )

        read_thread.start()
        write_thread.start()

        read_thread.join()
        write_thread.join()

    print("Finished!")