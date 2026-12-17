"""Replace selected files in a Godot 4 PCK without rebuilding its assets.

Usage: patch_pck.py INPUT.pck OUTPUT.pck PACK_PATH=LOCAL_FILE [...]
"""

from __future__ import annotations

import hashlib
import struct
import sys
from pathlib import Path


def read_u32(stream):
    return struct.unpack("<I", stream.read(4))[0]


def read_u64(stream):
    return struct.unpack("<Q", stream.read(8))[0]


def align(stream, boundary=16):
    stream.write(b"\0" * (-stream.tell() % boundary))


def patch(source: Path, target: Path, replacements: dict[str, Path]) -> None:
    with source.open("rb") as original:
        header = bytearray(original.read(112))
        if header[:4] != b"GDPC" or read_version(header) != 4:
            raise ValueError("Expected a Godot 4 PCK")
        index_offset = struct.unpack_from("<Q", header, 32)[0]
        original.seek(index_offset)
        entries = []
        for _ in range(read_u32(original)):
            path_length = read_u32(original)
            path_bytes = original.read(path_length)
            path = path_bytes.rstrip(b"\0").decode("utf-8")
            offset = read_u64(original)
            size = read_u64(original)
            digest = original.read(16)
            flags = original.read(4)
            entries.append((path, path_bytes, offset, size, digest, flags))
        missing = replacements.keys() - {entry[0] for entry in entries}
        if missing:
            raise ValueError(f"Paths missing from PCK: {sorted(missing)}")

        with target.open("wb") as output:
            output.write(header)
            updated = []
            for path, path_bytes, offset, size, digest, flags in entries:
                align(output)
                # Godot file offsets are relative to the 112-byte PCK header.
                new_offset = output.tell() - 112
                if path in replacements:
                    data = replacements[path].read_bytes()
                    output.write(data)
                    new_size = len(data)
                    new_digest = hashlib.md5(data).digest()
                else:
                    original.seek(offset + 112)
                    remaining = size
                    while remaining:
                        chunk = original.read(min(1024 * 1024, remaining))
                        if not chunk:
                            raise EOFError(f"Truncated PCK entry: {path}")
                        output.write(chunk)
                        remaining -= len(chunk)
                    new_size = size
                    new_digest = digest
                updated.append((path_bytes, new_offset, new_size, new_digest, flags))
            align(output)
            new_index_offset = output.tell()
            output.write(struct.pack("<I", len(updated)))
            for path_bytes, offset, size, digest, flags in updated:
                output.write(struct.pack("<I", len(path_bytes)))
                output.write(path_bytes)
                output.write(struct.pack("<QQ", offset, size))
                output.write(digest)
                output.write(flags)
            output.seek(32)
            output.write(struct.pack("<Q", new_index_offset))


def read_version(header: bytes) -> int:
    return struct.unpack_from("<I", header, 4)[0]


if __name__ == "__main__":
    if len(sys.argv) < 4:
        raise SystemExit(__doc__)
    changes = {}
    for spec in sys.argv[3:]:
        path, filename = spec.split("=", 1)
        changes[path] = Path(filename)
    patch(Path(sys.argv[1]), Path(sys.argv[2]), changes)
