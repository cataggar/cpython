"""The Python logo as a swarm of dots, drawn by Python itself.

This is a visual component for https://wazig.dev/. The page asks for its name
and sliders once, and then for a list of shapes for every frame.
"""

import math
import random
import re

from wit_world import exports
from wit_world.imports.types import (
    ComponentInfo,
    DrawShape,
    OutputKind,
    ParamSpec,
    PixelFrame,
    Role,
    ShapeTag,
)

# The two halves of the logo, from Platforms/Windows/icons/logo.svg in CPython.
# The first outline of each is the snake's eye.
BLUE = """
M792.441-295.763C786.496-295.763 781.697-290.979 781.697-285.062
781.697-279.166 786.496-274.382 792.441-274.382 798.365-274.382
803.184-279.166 803.184-285.062 803.184-290.979 798.365-295.763
792.441-295.763ZM823.472-312.998C833.277-313.043 843.484-312.329
853.336-310.724 868.899-308.185 882-296.728 882-281.516L882-228.072C882-212.398
869.282-199.557 853.336-199.557L796.03-199.557C776.58-199.557 760.189-183.169
760.189-164.641L760.189-139 740.485-139C723.817-139 714.114-150.877
710.037-167.494 704.538-189.82 704.772-203.124 710.037-224.505 714.602-243.159
729.189-253 745.857-253L767.365-253 824.693-253 824.693-260.134 767.365-260.134
767.365-281.516C767.365-297.715 771.76-306.527 796.03-310.724 804.268-312.151
813.668-312.953 823.472-312.998Z
"""
YELLOW = """
M857.377-117.071C851.466-117.071 846.655-112.267 846.655-106.348
846.655-100.406 851.466-95.6026 857.377-95.6026 863.31-95.6026 868.099-100.406
868.099-106.348 868.099-112.267 863.31-117.071 857.377-117.071ZM889.563-253
911.007-253C927.662-253 935.502-240.696 939.614-224.39 945.334-201.743
945.589-184.804 939.614-167.148 933.828-150 927.642-138.539
911.007-138.539L882.402-138.539 825.211-138.539 825.211-131.375 882.402-131.375
882.402-109.908C882.402-93.6435 868.205-85.4055 853.796-81.2973 832.12-75.1034
814.722-76.0513 796.606-81.2973 781.476-85.6801 768-94.6332
768-109.908L768-163.568C768-179.01 780.947-192.199 796.606-192.199L853.796-192.199C872.846-192.199
889.563-208.568 889.563-227.971Z
"""
CENTER = 825, -194.5
HEIGHT = 237

PARAMS = [
    ParamSpec("Dots", 300, 2400, 1200, 50),
    ParamSpec("Size", 0.2, 1.2, 0.85, 0.01),
    ParamSpec("Wave", 0, 1, 0.35, 0.01),
    ParamSpec("Snap", 0, 1, 0.45, 0.01),
    ParamSpec("Push", 0, 1, 0.5, 0.01),
    ParamSpec("Glow", 0, 1, 0.4, 0.01),
]


def linear(color):
    """Turn "#rrggbb" into linear light, which the page wants."""
    channels = (int(color[i : i + 2], 16) / 255 for i in (1, 3, 5))
    return [
        c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
        for c in channels
    ]


# Each half goes from a lighter color to the one in the logo.
COLORS = [
    (linear("#6db3e8"), linear("#366a96")),
    (linear("#ffe873"), linear("#ffc836")),
]
BACKGROUND = 0.0014, 0.0024, 0.0060


def outlines(path):
    """Yield the outlines of an SVG path as lists of points around (0, 0)."""
    numbers, command, points = [], None, []
    for token in re.findall(r"[MLCZ]|-?[\d.]+", path):
        if token == "Z":
            yield [(x - CENTER[0], y - CENTER[1]) for x, y in points]
            points = []
        elif token.isalpha():
            command = token
        else:
            numbers.append(float(token))
            if command == "C" and len(numbers) == 6:
                points += curve(points[-1], *zip(numbers[::2], numbers[1::2]))
                numbers = []
            elif command != "C" and len(numbers) == 2:
                points.append(tuple(numbers))
                numbers = []


def curve(a, b, c, d, steps=12):
    """Yield points on the cubic Bézier curve from a to d."""
    for i in range(1, steps + 1):
        t = i / steps
        s = 1 - t
        yield tuple(
            s * s * s * p + 3 * s * s * t * q + 3 * s * t * t * r + t * t * t * u
            for p, q, r, u in zip(a, b, c, d)
        )


HALVES = [list(outlines(BLUE)), list(outlines(YELLOW))]


def crossings(half, y):
    """Return where the outlines cross the horizontal line at y, in order."""
    return sorted(
        x0 + (y - y0) * (x1 - x0) / (y1 - y0)
        for points in half
        for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1])
        if (y0 <= y) != (y1 <= y)
    )


def area(points):
    pairs = zip(points, points[1:] + points[:1])
    return abs(sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in pairs)) / 2


# The eyes are holes.
AREA = sum(area(body) - area(eye) for eye, body in HALVES)


def fill(count):
    """Yield about `count` places (x, y, half) on a grid of triangles."""
    step = math.sqrt(AREA / count / math.sin(math.radians(60)))
    row_step = step * math.sin(math.radians(60))
    rows = math.ceil(HEIGHT / row_step)
    for half, shape in enumerate(HALVES):
        for row in range(rows + 1):
            y = (row - rows / 2) * row_step
            edges = crossings(shape, y)
            for left, right in zip(edges[::2], edges[1::2]):
                shift = row % 2 / 2
                column = math.ceil(left / step - shift)
                while (x := (column + shift) * step) < right:
                    yield x, y, half
                    column += 1


class Swarm:
    """The dots: where each one belongs, where it is, and how fast it moves."""

    def __init__(self, count, old=None):
        chance = random.Random(count)
        self.count = count
        self.homes = []
        self.dots = []
        self.shapes = []
        self.halos = []
        for x, y, half in fill(count):
            blend = min(1, max(0, 0.5 + (x + y) / HEIGHT))
            light, dark = COLORS[half]
            color = [a + (b - a) * blend for a, b in zip(light, dark)]
            self.homes.append((x, y, x / 26, y / 26, *color))
            # The halves arrive from opposite sides, turning.
            angle = chance.uniform(-1.2, 1.2) + math.pi * half + math.pi
            far = chance.uniform(1.0, 2.4) * HEIGHT
            start = [math.cos(angle) * far, math.sin(angle) * far, 0.0, 0.0]
            self.dots.append(start)
            self.shapes.append(circle(*color, 1.0))
            if len(self.shapes) % 6 == 0:
                # Three circles, one in the other, for a soft edge.
                for spread in (9, 6, 3.5):
                    self.halos.append((circle(*color, 0.0), start, spread))
        if old:
            # Another number of dots: start from the ones that are there.
            for i, dot in enumerate(self.dots):
                dot[:] = old.dots[i * len(old.dots) // len(self.dots)]
        self.radius = math.sqrt(AREA / len(self.homes) / math.pi)

    def move(self, time, delta, pointer, pressed, wave, snap, push):
        """Move every dot by one time step."""
        sin = math.sin
        pull = (20 + 160 * snap) * delta
        drag = math.exp(-(3 + 6 * snap) * delta)
        sway = 9 * wave
        t = time * 1.6
        px, py = pointer or (1e6, 1e6)
        reach = 34 + 60 * push
        near = reach * reach
        force = 9000 * push * delta * (2.5 if pressed else 1)
        turn = 0.9 if pressed else 0.25
        for dot, home in zip(self.dots, self.homes):
            x, y, vx, vy = dot
            hx, hy, wx, wy = home[:4]
            vx = (vx + (hx + sway * sin(wy + t) - x) * pull) * drag
            vy = (vy + (hy + sway * sin(wx - t) - y) * pull) * drag
            dx = x - px
            dy = y - py
            distance = dx * dx + dy * dy
            if distance < near:
                # Away from the pointer, and a little around it.
                f = force * (1 - distance / near) / (math.sqrt(distance) + 4)
                vx += (dx - dy * turn) * f
                vy += (dy + dx * turn) * f
            dot[:] = x + vx * delta, y + vy * delta, vx, vy

    def draw(self, cx, cy, scale, size, glow):
        """Update the shapes and return them, halos first."""
        radius = self.radius * scale * size
        for shape, dot, home in zip(self.shapes, self.dots, self.homes):
            x, y, vx, vy = dot
            r, g, b = home[4:]
            # Fast dots are brighter and smaller.
            heat = min(0.7, (vx * vx + vy * vy) * 4e-6)
            shape.x0 = cx + x * scale
            shape.y0 = cy + y * scale
            shape.radius_or_width = radius * (1 - heat * 0.5)
            shape.r = r + (1 - r) * heat
            shape.g = g + (1 - g) * heat
            shape.b = b + (1 - b) * heat
        if glow <= 0:
            return self.shapes
        for shape, dot, spread in self.halos:
            shape.x0 = cx + dot[0] * scale
            shape.y0 = cy + dot[1] * scale
            shape.radius_or_width = radius * spread
            shape.a = 0.05 * glow
        return [halo[0] for halo in self.halos] + self.shapes


def circle(r, g, b, a):
    return DrawShape(ShapeTag.FILL_CIRCLE, 0, 0, 0, 0, 0, 0, 1, r, g, b, a)


class Source(exports.Source):
    swarm = None

    def describe(self):
        return ComponentInfo(
            id="python",
            title="Python",
            summary="The Python logo as a swarm of dots, drawn by Python "
            "itself. Push them with the pointer, or press.",
            role=Role.GENERATOR,
            preferred_output=OutputKind.VECTOR_SCENE,
            params=PARAMS,
        )

    def render_vector(self, ctx):
        dots, size, wave, snap, push, glow = [
            ctx.params[i] if i < len(ctx.params) else param.default_val
            for i, param in enumerate(PARAMS)
        ]
        count = min(2400, max(300, round(dots)))
        if self.swarm is None or self.swarm.count != count:
            self.swarm = Swarm(count, self.swarm)

        width, height = max(1, ctx.width), max(1, ctx.height)
        # A little above the middle, because the page has its sliders below.
        scale = min(width, height) * 0.64 / HEIGHT
        cx, cy = width / 2, height * 0.45
        pointer = None
        if 0 < ctx.pointer_x < width and 0 < ctx.pointer_y < height:
            pointer = (ctx.pointer_x - cx) / scale, (ctx.pointer_y - cy) / scale

        # A slow frame takes several steps, so that the dots do not overshoot.
        delta = min(0.25, max(0, ctx.delta_sec))
        steps = math.ceil(delta * 30)
        for step in range(steps):
            time = ctx.time_sec - delta * (1 - (step + 1) / steps)
            self.swarm.move(
                time,
                delta / steps,
                pointer,
                ctx.pointer_down,
                wave,
                snap,
                push,
            )
        background = DrawShape(
            ShapeTag.FILL_RECT, 0, 0, width, height, 0, 0, 0, *BACKGROUND, 1
        )
        return [background, *self.swarm.draw(cx, cy, scale, size, glow)]

    def render_pixels(self, ctx):
        """The same picture in 96 rows, for hosts that only take pixels."""
        height = 96
        width = max(1, min(384, round(height * ctx.width / max(1, ctx.height))))
        shrink = height / max(1, ctx.height)
        ctx.width, ctx.height = width, height
        ctx.pointer_x *= shrink
        ctx.pointer_y *= shrink
        rgba = bytearray(b"\5\7\x12\xff" * (width * height))
        for shape in self.render_vector(ctx)[1:]:
            x, y = round(shape.x0), round(shape.y0)
            if shape.a == 1 and 0 <= x < width and 0 <= y < height:
                color = (shape.r, shape.g, shape.b)
                at = (y * width + x) * 4
                rgba[at : at + 3] = (round(255 * c ** (1 / 2.2)) for c in color)
        return PixelFrame(width, height, bytes(rgba))