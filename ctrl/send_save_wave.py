import serial
import wave
import threading
import sys

SERIAL_PORT_NAME = "/dev/cu.usbserial-88740424013C1"
BAUD_RATE = 115200
SAMPLE_RATE = 8000


def receive_wav(ser, nframes):
    print("Recording audio...", flush=True)

    ypoints = bytearray()

    while len(ypoints) < nframes:
        data = ser.read(1)

        if not data:
            print(
                f"No data received in the last second. "
                f"Total: {len(ypoints)}/{nframes}",
                flush=True
            )
            continue

        ypoints.extend(data)

        if len(ypoints) == 1:
            print(f"First byte received: {data[0]}", flush=True)

        if len(ypoints) % 1000 == 0:
            print(
                f"Received {len(ypoints)}/{nframes} bytes",
                flush=True
            )

    with wave.open("output.wav", "wb") as wf:
        wf.setframerate(SAMPLE_RATE)
        wf.setnchannels(1)
        wf.setsampwidth(1)
        wf.writeframes(ypoints)

    print("Recording saved to output.wav")


def send_wav(ser, frames):
    print(f"Sending {len(frames)} bytes...", flush=True)

    written = ser.write(frames)
    ser.flush()

    print(f"WAV file sent. {written} bytes sent", flush=True)




if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 audio.py <filename>")
        exit()

    filename = sys.argv[1]

    with wave.open(filename, "rb") as wav_file:
        assert wav_file.getnchannels() == 1
        assert wav_file.getsampwidth() == 1
        assert wav_file.getframerate() == SAMPLE_RATE

        nframes = wav_file.getnframes()
        frames = wav_file.readframes(nframes)

    print(f"Input samples: {nframes}")

    with serial.Serial(
        SERIAL_PORT_NAME,
        BAUD_RATE,
        timeout=1
    ) as ser:

        ser.reset_input_buffer()

        print("Serial port initialized")

        read_thread = threading.Thread(
            target=receive_wav,
            args=(ser, nframes)
        )

        write_thread = threading.Thread(
            target=send_wav,
            args=(ser, frames)
        )

        read_thread.start()
        write_thread.start()

        read_thread.join()
        write_thread.join()

    print("Finished!")