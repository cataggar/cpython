import os
import time

import wit_world
from wit_world import exports
from wit_world.exports import echo
from wit_world.exports.echo import Color, Point
from wit_world.imports.units import Length, Unit
from wit_world.types import Err, Ok, Some


class WitWorld(wit_world.WitWorld):
    def double(self, x):
        return 2 * x


class Convert(exports.Convert):
    def to_meters(self, distance):
        if distance.unit is Unit.METER:
            return distance
        return Length(distance.value * 0.3048, Unit.METER)

    def parse(self, name):
        return Unit.__members__.get(name.upper())


class Echo(exports.Echo):
    def numbers(self, *args):
        return args

    def floats(self, a, b):
        return a, b

    def negate(self, value):
        assert type(value) is bool
        return not value

    def next_char(self, c):
        return chr(ord(c) + 1)

    def text(self, s):
        return s[::-1]

    def octets(self, data):
        assert type(data) is bytes
        return bytearray(reversed(data))

    def move_point(self, p, by):
        dx, dy = by
        return Point(p.x + dx, p.y_pos + dy, p.tag and p.tag.upper())

    def points(self, p):
        assert all(type(point) is Point for point in p)
        return p[::-1]

    def first(self, p):
        return p[0] if p else None

    def other_color(self, c):
        return Color.DARK_GREEN if c is Color.RED else Color.RED

    def permissions(self, a):
        return a ^ echo.Access.WRITE_ALL

    def double_shape(self, s):
        match s:
            case echo.Shape_Circle(radius):
                return echo.Shape_Circle(radius * 2)
            case echo.Shape_Square(point):
                return echo.Shape_Square(Point(-point.x, -point.y_pos, None))
            case echo.Shape_Named(name):
                return echo.Shape_Named(name + "!")
            case echo.Shape_Nothing():
                return s

    def shape_list(self, s):
        return [self.double_shape(shape) for shape in s]

    def sort_names(self, n):
        return sorted(n)

    def nested(self, v):
        match v:
            case None:
                return Some(None)
            case Some(None):
                return Some(1)
            case Some(value):
                return Some(value + 1) if value < 10 else None

    def results(self, v):
        return [
            Err(str(r.value)) if type(r) is Ok else Ok(len(r.value)) for r in v
        ]

    def divide(self, a, b):
        try:
            return a // b
        except ZeroDivisionError as e:
            raise Err(str(e)) from None

    def check(self, ok):
        if not ok:
            raise Err(None)

    def many(self, *args):
        return "-".join(args)

    def lambda_(self, from_):
        return from_ + 1

    def nothing(self):
        pass

    def wait(self, seconds):
        start = time.monotonic()
        time.sleep(seconds)
        waited = time.monotonic() - start >= seconds
        return f"{waited} {'provider.py' in os.listdir('/')}"

    def async_result(self, fail):
        if fail:
            raise Err(Point(1, 2.5, "why"))
        return ["a", "", "c"]

    def crash(self):
        print("about to crash")
        raise RuntimeError("on purpose")
