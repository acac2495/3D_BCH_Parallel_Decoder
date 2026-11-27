#!/usr/bin/env python3
"""Send test cubes to the ZCU102 over UART, receive the decoded cubes, and show the result.

For each test vector (a 3375-bit cube written as 844 hex digits, same format as
cube_in_vectors.hex / your test-vector document):
    1. sends 422 raw bytes  (byte 0 = cube bits [7:0], LSB first)
    2. waits for 422 bytes back (decoded cube, same layout)
    3. prints input weight, output weight, and whether the cube decoded to all zeros

Usage:
    python bch_client.py --list
    python bch_client.py -p COM10 -f cubein_hex_of_different_cases.md
    python bch_client.py -p COM10 -f cube_in_vectors.hex --raw
"""
import argparse
import re
import time
import serial
import serial.tools.list_ports

N = 15
NBITS = N * N * N                 # 3375
NUM_BYTES = (NBITS + 7) // 8      # 422
MASK = (1 << NBITS) - 1


def load_vectors(path):
    """Pick out every long hex string (>= 800 hex digits) from the file, one per line.
    Works on a plain .hex file and on the markdown test document."""
    vectors = []
    with open(path, errors="ignore") as f:
        for line in f:
            s = line.strip()
            if re.fullmatch(r"[0-9a-fA-F]{800,}", s):
                vectors.append(int(s, 16) & MASK)
    return vectors


def cube_to_bytes(v):
    return v.to_bytes(NUM_BYTES, "little")          # byte 0 = bits [7:0]


def bytes_to_cube(b):
    return int.from_bytes(b, "little") & MASK


def read_exact(ser, n, timeout):
    """Read n bytes; give up after `timeout` seconds with no progress."""
    data = bytearray()
    ser.timeout = timeout
    while len(data) < n:
        chunk = ser.read(n - len(data))
        if not chunk:
            break
        data.extend(chunk)
    return bytes(data)


def run_vector(ser, idx, v, raw=False, timeout=3.0):
    ser.reset_input_buffer()
    ser.write(cube_to_bytes(v))
    ser.flush()
    t0 = time.time()
    resp = read_exact(ser, NUM_BYTES, timeout)
    dt = time.time() - t0
    print(f"\n=== Vector {idx}: input weight {bin(v).count('1')} bits ===")
    if len(resp) < NUM_BYTES:
        print(f"TIMEOUT: got {len(resp)} / {NUM_BYTES} bytes back "
              "(check port, board programmed, press CPU_RESET and retry)")
        return None
    out = bytes_to_cube(resp)
    w = bin(out).count("1")
    if w == 0:
        print(f"Result: all zeros -> corrected   ({dt*1000:.0f} ms round trip)")
    else:
        pos = [i for i in range(NBITS) if (out >> i) & 1]
        print(f"Result: {w} bit(s) still set -> NOT corrected   ({dt*1000:.0f} ms)")
        print("Set bit indices:", pos[:20], "..." if len(pos) > 20 else "")
    if raw:
        for off in range(0, len(resp), 16):
            print(f"{off:04x}: " + " ".join(f"{b:02x}" for b in resp[off:off + 16]))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-p", "--port", help="serial port, e.g. COM10 or /dev/ttyUSB2")
    ap.add_argument("-b", "--baud", type=int, default=115200)
    ap.add_argument("-f", "--file", help="file containing the test vectors (hex)")
    ap.add_argument("--raw", action="store_true", help="also print a hex dump of each result")
    ap.add_argument("--list", action="store_true", help="list serial ports and exit")
    args = ap.parse_args()

    if args.list:
        for p in serial.tools.list_ports.comports():
            print(f"{p.device}: {p.description}")
        return
    if not args.port or not args.file:
        ap.error("need --port and --file (use --list to see ports)")

    vectors = load_vectors(args.file)
    if not vectors:
        ap.error("no 844-digit hex vectors found in that file")
    print(f"Loaded {len(vectors)} vector(s) from {args.file}")

    with serial.Serial(args.port, args.baud, bytesize=8, parity="N", stopbits=1) as ser:
        clean = 0
        for i, v in enumerate(vectors, 1):
            out = run_vector(ser, i, v, raw=args.raw)
            if out == 0:
                clean += 1
        print(f"\nSummary: {clean} / {len(vectors)} vectors decoded to all zeros")


if __name__ == "__main__":
    main()
