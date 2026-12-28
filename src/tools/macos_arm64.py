"""Extract the Apple Silicon slice before Godot signs the exported app."""
import struct
import sys
from zipfile import ZipFile

ARM64 = 0x0100000C


def arm64_slice(data):
    magic, count = struct.unpack_from(">II", data)
    if magic != 0xCAFEBABE:
        raise ValueError("Expected the universal Godot macOS template")
    for i in range(count):
        cpu, _, offset, size, _ = struct.unpack_from(">5I", data, 8 + 20 * i)
        if cpu == ARM64:
            binary = data[offset:offset + size]
            if len(binary) == size and struct.unpack_from("<II", binary) == (0xFEEDFACF, ARM64):
                return binary
    raise ValueError("No valid arm64 executable in template")


def prepare(source, target):
    prefix = "macos_template.app/Contents/MacOS/godot_macos_"
    with ZipFile(source) as src, ZipFile(target, "x") as dst:
        for entry in src.infolist():
            if not entry.filename.startswith(prefix):
                dst.writestr(entry, src.read(entry))
        dst.writestr(prefix + "release.arm64", arm64_slice(src.read(prefix + "release.universal")))


if __name__ == "__main__":
    prepare(*sys.argv[1:])
