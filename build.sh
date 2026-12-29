#!/bin/sh
# Builds python.wasm from logo.py: sh build.sh
#
# Needs git, wazig 1.0.0-beta.3 or newer, and Wasmtime 52 or newer. The first
# time takes a few minutes, because it compiles Python.
set -eu

# The commit of cataggar/cpython to build Python from.
cpython=8d07e7ed83f109d3fb6ab6517b113f942cb264d9

here=$(cd "$(dirname "$0")" && pwd)
source=$here/cpython
if [ "$(git -C "$source" rev-parse HEAD 2>/dev/null || true)" != "$cpython" ]; then
    rm -rf "$source"
    git init -q "$source"
    git -C "$source" fetch -q --depth 1 https://github.com/cataggar/cpython.git "$cpython"
    git -C "$source" checkout -q FETCH_HEAD
fi

# Python contains the date it was compiled. With this one, everybody gets the
# same file.
SOURCE_DATE_EPOCH=$(git -C "$source" show -s --format=%ct)
export SOURCE_DATE_EPOCH

cd "$source"
wazig build component -Doptimize=ReleaseSmall -Dcomponent-name=visual \
    "-Dapp=$here/logo.py" "-Dwit=$here/wit" -Dworld=visual-generator
cd "$here"
wazig run pack.zig -- "$source/zig-out/bin/visual.wasm" python.wasm
ls -l python.wasm
