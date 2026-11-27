#!/usr/bin/env python3
"""Receive decoded 3D BCH cubes from the ZCU102 over UART and show them on the terminal.

Each test vector arrives as NUM_BYTES raw bytes (8N1, 115200 by default).
Byte 0 holds cube_out[7:0], with bit 0 the least significant bit (cube_out[0]), and so on.
The cube is 15*15*15 = 3375 bits; the last byte is padded with zeros.

Usage:
    python read_cube.py --list              # show available serial ports
    python read_cube.py -p COM5             # Windows
    python read_cube.py -p /dev/ttyUSB2     # Linux
Press the north button (SW18) on the board to send each vector. Ctrl+C to quit.
"""
import argparse
import sys
import serial
import serial.tools.list_ports

N = 15
NBITS = N * N * N                 # 3375
NUM_BYTES = (NBITS + 7) // 8      # 422


def read_vector(ser, num_bytes=NUM_BYTES, idle_timeout=1.0):
    """Block until the first byte arrives, then collect num_bytes bytes.
    Returns the bytes received (may be shorter than num_bytes if the line goes quiet)."""
    ser.timeout = None            # wait forever for the first byte
    first = ser.read(1)
    if not first:
        return b""
    data = bytearray(first)
    ser.timeout = idle_timeout    # then give up if the line is idle for this long
    while len(data) < num_bytes:
        chunk = ser.read(num_bytes - len(data))
        if not chunk:
            break
        data.extend(chunk)
    return bytes(data)


def to_bits(data):
    """bits[i] = cube_out[i] (LSB-first within each byte), trimmed to 3375 bits."""
    bits = [(data[i // 8] >> (i % 8)) & 1 for i in range(min(len(data) * 8, NBITS))]
    return bits


def show_vector(idx, data, raw=False, layers=False):
    print(f"\n=== Vector {idx}: received {len(data)} / {NUM_BYTES} bytes ===")
    if len(data) < NUM_BYTES:
        print("WARNING: incomplete vector (check baud rate / board state)")
        return
    bits = to_bits(data)
    ones = [i for i, b in enumerate(bits) if b]
    if not ones:
        print("Result: all zeros -> decoded cleanly (zero codeword)")
    else:
        print(f"Result: {len(ones)} bit(s) set -> NOT all zeros")
        shown = ones[:20]
        print("Set bit indices:", shown, "..." if len(ones) > 20 else "")
    if raw:
        for off in range(0, len(data), 16):
            row = data[off:off + 16]
            print(f"{off:04x}: " + " ".join(f"{b:02x}" for b in row))
    if layers:
        # Assumed ordering: 15 layers of 15x15 bits, index = z*225 + y*15 + x.
        # Adjust if top_3d lays the cube out differently.
        for z in range(N):
            print(f"-- layer {z} --")
            for y in range(N):
                print("".join(str(bits[z * N * N + y * N + x]) if z * N * N + y * N + x < len(bits) else "?"
                              for x in range(N)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-p", "--port", help="serial port, e.g. COM5 or /dev/ttyUSB2")
    ap.add_argument("-b", "--baud", type=int, default=115200)
    ap.add_argument("-n", "--vectors", type=int, default=5, help="stop after this many vectors (0 = run forever)")
    ap.add_argument("--raw", action="store_true", help="also print a hex dump")
    ap.add_argument("--layers", action="store_true", help="also print the cube as 15 layers of 15x15 bits")
    ap.add_argument("--list", action="store_true", help="list serial ports and exit")
    args = ap.parse_args()

    if args.list:
        for p in serial.tools.list_ports.comports():
            print(f"{p.device}: {p.description}")
        return
    if not args.port:
        ap.error("need --port (use --list to see ports)")

    with serial.Serial(args.port, args.baud, bytesize=8, parity="N", stopbits=1) as ser:
        ser.reset_input_buffer()
        print(f"Listening on {args.port} @ {args.baud} 8N1. Press SW18 on the board...")
        count = 0
        try:
            while args.vectors == 0 or count < args.vectors:
                data = read_vector(ser)
                count += 1
                show_vector(count, data, raw=args.raw, layers=args.layers)
        except KeyboardInterrupt:
            print("\nStopped.")


if __name__ == "__main__":
    main()