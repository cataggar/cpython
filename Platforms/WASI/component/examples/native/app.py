"""A command that uses a C and a Zig extension module."""

import sys

import checksum
import fastmath

a, b = map(int, sys.argv[1:3])
print(f"gcd({a}, {b}) = {fastmath.gcd(a, b)}")
print(f"crc32 = {checksum.crc32(b'hello'):#x}")
