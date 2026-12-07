"""Beacon argument packing for BOF tasks (FR-14, FR-20).

Packing semantics mirror trustedsec's beacon_generate.py (BeaconPack)
exactly, plus a raw-bytes variant used by some upstream helpers:

- short   : int16, little endian
- int     : int32, little endian
- str     : int32 (len + 1) prefix, UTF-8 bytes, NUL padded
- wstr    : int32 (byte len + 2) prefix, UTF-16LE bytes, double-NUL padded
- binary  : int32 (len) prefix, raw bytes, no terminator (CS bofpack 'b')

The final blob is prefixed with the int32 total size, matching the beacon
argument convention (BeaconDataParse skips the first 4 bytes).
"""
import struct


class BofPack:
    def __init__(self):
        self.buffer = b""
        self.size = 0

    def add_short(self, value: int):
        self.buffer += struct.pack("<h", value)
        self.size += 2
        return self

    def add_int(self, value: int):
        self.buffer += struct.pack("<i", value)
        self.size += 4
        return self

    def add_long(self, value: int):
        self.buffer += struct.pack("<q", value)
        self.size += 8
        return self

    def add_str(self, value):
        if isinstance(value, str):
            value = value.encode("utf-8")
        fmt = "<L{}s".format(len(value) + 1)
        self.buffer += struct.pack(fmt, len(value) + 1, value)
        self.size += struct.calcsize(fmt)
        return self

    def add_wstr(self, value):
        if isinstance(value, str):
            value = value.encode("utf-16_le")
        fmt = "<L{}s".format(len(value) + 2)
        self.buffer += struct.pack(fmt, len(value) + 2, value)
        self.size += struct.calcsize(fmt)
        return self

    def add_binary(self, value):
        if isinstance(value, str):
            value = value.encode("utf-8")
        fmt = "<L{}s".format(len(value))
        self.buffer += struct.pack(fmt, len(value), value)
        self.size += struct.calcsize(fmt)
        return self

    # trustedsec beacon_generate.py naming, for drop-in parity
    addshort = add_short
    addint = add_int
    addlong = add_long
    addstr = add_str
    addWstr = add_wstr
    addbinary = add_binary

    def getbuffer(self) -> bytes:
        """Full argument blob, including the int32 total-size prefix."""
        return struct.pack("<L", self.size) + self.buffer

    def get_base64(self) -> str:
        import base64
        return base64.b64encode(self.getbuffer()).decode()


def pack(*fields) -> bytes:
    """Convenience: pack (kind, value) tuples in one call.

    kinds: 'short'/'h', 'int'/'i', 'long'/'l', 'str'/'z', 'wstr'/'s',
           'binary'/'b'
    """
    bp = BofPack()
    for kind, value in fields:
        k = kind.lower()
        if k in ("short", "h"):
            bp.add_short(value)
        elif k in ("int", "i"):
            bp.add_int(value)
        elif k in ("long", "l"):
            bp.add_long(value)
        elif k in ("str", "z"):
            bp.add_str(value)
        elif k in ("wstr", "s"):
            bp.add_wstr(value)
        elif k in ("binary", "b"):
            bp.add_binary(value)
        else:
            raise ValueError("unknown bofpack field kind: " + kind)
    return bp.getbuffer()
