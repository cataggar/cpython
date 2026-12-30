# The Python logo as a WebAssembly component

A swarm of dots that forms the Python logo, for the live demo on <https://wazig.dev/>. The dots are placed, moved, and colored by [`logo.py`](logo.py), which runs in CPython inside the component.

This branch has no history in common with CPython. It only holds this example.

## Try it

1. Install [zabt](https://github.com/wazig-dev/zabt) 1.0.0-beta.3 or newer, a set of WebAssembly tools, with [ghr](https://cataggar.github.io/ghr/):

   ```sh
   ghr install wazig-dev/zabt
   ```

2. Download the component (15 MB) with zabt, which saves it as `visuals-python.wasm`:

   ```sh
   zabt oci pull ghcr.io/wazig-dev/visuals-python:0.1.1
   ```

3. Open <https://wazig.dev/>, and drag and drop `visuals-python.wasm` onto the page.

Push the dots with the pointer, or press. The sliders change their number, size, and movement. You can put other visuals below, or the Kaleidoscope on top.

The reference does not work in the OCI tab of the page, because GHCR does not let web pages download from it.

## Build it

You need [wazig](https://github.com/wazig-dev/wazig) 1.0.0-beta.3 or newer and [Wasmtime](https://wasmtime.dev/) 52 or newer:

```sh
sh build.sh
node test.mjs python.wasm
```

| File | What it does |
| --- | --- |
| `logo.py` | The visual |
| `wit/visual.wit` | The interface, [`wazig:visual`](https://github.com/wazig-dev/wazig.dev/blob/main/wit/visual.wit) |
| `build.sh` | Compiles Python and the visual, with [`wazig build component`](https://github.com/cataggar/cpython/blob/wasi/Platforms/WASI/README.md#building-python-apps-as-components) of CPython |
| `pack.zig` | Makes the component run without WASI |
| `test.mjs` | Draws some frames with the loader of the page |

## Write your own

Replace `logo.py`. The class `Source` has three methods: `describe` returns the name and the sliders, `render_vector` a list of shapes, and `render_pixels` a picture. Python starts in about 0.2 seconds, and draws 1,800 shapes in about 7 ms.

The page gives components nothing but the size, the time, the pointer, and the sliders. `pack.zig` therefore answers what Python asks WASI for when it starts. Everything else stops the visual:

- There are no files, no sockets, and no `print()`.
- `time.time()` is always 0. Use `ctx.time_sec`.
- `random` gives the same numbers each time.
- An exception shows up as "It crashed: unreachable". To see the traceback, run the component from before `pack.zig`:

  ```sh
  wasmtime run --config cpython/Platforms/WASI/wasmtime.toml \
      --invoke 'describe()' cpython/zig-out/bin/visual.wasm
  ```

## License

The code is under the license of CPython, the [PSF License Agreement](LICENSE). `python.wasm` contains CPython.

"Python" and the Python logos are trademarks of the Python Software Foundation. The outlines come from `Platforms/Windows/icons/logo.svg` in CPython.

This example was written with GitHub Copilot (AI-generated content).
