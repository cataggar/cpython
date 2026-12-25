"""Runs as a command: arguments, files, standard streams, and exit status."""

import asyncio
import datetime
import json
import os
import re
import sys

import command_helper

assert sys.path == [], sys.path
assert command_helper.double(21) == 42
# C code imports _strptime by name, and the codec is looked up by name.
assert datetime.datetime.strptime("2026-12-25", "%Y-%m-%d").month == 12
assert "\N{EURO SIGN}".encode("cp1252") == b"\x80"
assert json.loads(re.sub("a", "1", "[a, a]")) == [1, 1]
assert callable(exit)
assert callable(asyncio.run)

with open("/data/message.txt", "w", encoding="utf-8") as file:
    file.write("written\n")
with open("/data/message.txt", encoding="utf-8") as file:
    print(
        file.read().strip(),
        sys.stdin.read().strip(),
        sys.argv[1:],
        os.environ["NAME"],
    )
print("to stderr", file=sys.stderr)
sys.exit(7)
