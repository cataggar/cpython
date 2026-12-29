// Runs the visual with the loader of https://wazig.dev/: node test.mjs python.wasm
// Needs Node.js 22 or newer.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const response = await fetch("https://wazig.dev/web/component.js");
assert.ok(response.ok);
const loader = await import(`data:text/javascript,${encodeURIComponent(await response.text())}`);

const { exports, memoryBytes } = await loader.instantiateComponent(readFileSync(process.argv[2]), {});
const source = exports["wazig:visual/source@0.1.0"];

let started = performance.now();
const info = source.describe();
assert.equal(info.id, "python");
console.log(`describe: ${info.title}, ${Math.round(performance.now() - started)} ms with the start of Python`);

let time = 0;
function context(params, extra) {
  time += 1 / 60;
  return {
    "time-sec": time,
    "delta-sec": 1 / 60,
    width: 1000,
    height: 700,
    "pointer-x": -1,
    "pointer-y": -1,
    "pointer-down": false,
    params: Float32Array.from(params),
    ...extra,
  };
}

const pressed = { "pointer-x": 480, "pointer-y": 300, "pointer-down": true };
for (const [name, params, extra] of [
  ["default", info.params.map((p) => p["default-val"]), {}],
  ["lowest", info.params.map((p) => p["min-val"]), {}],
  ["highest, pressed", info.params.map((p) => p["max-val"]), pressed],
  ["one slow frame per second", info.params.map((p) => p["default-val"]), { "delta-sec": 1 }],
  ["empty stage, no params", [], { width: 0, height: 0 }],
]) {
  const milliseconds = [];
  let shapes;
  for (let i = 0; i < 120; i++) {
    started = performance.now();
    shapes = source["render-vector"](context(params, extra));
    milliseconds.push(performance.now() - started);
  }
  assert.ok(shapes.length > 250 && shapes.length <= 8192, `${shapes.length} shapes`);
  const { buffer, byteOffset } = shapes.__rawShapes;
  // Twelve fields each. The first is the kind of shape.
  const numbers = new Float32Array(buffer, byteOffset, shapes.length * 12);
  assert.ok(numbers.every((n, i) => i % 12 === 0 || Number.isFinite(n)));
  milliseconds.sort((a, b) => a - b);
  console.log(`${name}: ${shapes.length} shapes, ${milliseconds[60].toFixed(1)} ms a frame`);
}

const { width, height, rgba } = source["render-pixels"](context([], {}));
assert.equal(rgba.length, width * height * 4);
console.log(`pixels: ${width} × ${height}. Memory: ${Math.round(memoryBytes() / 2 ** 20)} MB`);
