"""Calls every function in provider.py, through the imported interface."""

import math
import traceback

from wit_world import exports
from wit_world.exports.palette import Paint
from wit_world.imports import echo
from wit_world.imports.echo import Color, Point
from wit_world.types import Err, Ok, Some


def raises(exception, function, *args):
    try:
        function(*args)
    except exception as e:
        return e
    raise AssertionError(f"{function.__name__}{args} did not raise")


def equal(actual, expected):
    assert actual == expected, f"{actual!r} != {expected!r}"
    assert type(actual) is type(expected), f"{actual!r}, {expected!r}"


def check_values():
    low = (0, -(2**7), 0, -(2**15), 0, -(2**31), 0, -(2**63))
    high = (
        2**8 - 1,
        2**7 - 1,
        2**16 - 1,
        2**15 - 1,
        2**32 - 1,
        2**31 - 1,
        2**64 - 1,
        2**63 - 1,
    )
    equal(echo.numbers(*low), low)
    equal(echo.numbers(*high), high)
    equal(echo.floats(1.5, -0.1), (1.5, -0.1))
    assert all(map(math.isnan, echo.floats(math.nan, math.nan)))
    equal(echo.negate(False), True)
    equal(echo.next_char("\U0001f40d"), "\U0001f40e")
    equal(echo.text("a\0é\U0001f40d"), "\U0001f40dé\0a")
    equal(echo.text(""), "")
    equal(echo.text("x" * 100_000), "x" * 100_000)
    equal(echo.octets(b""), b"")
    equal(echo.octets(bytearray(range(256))), bytes(reversed(range(256))))
    equal(echo.move_point(Point(1, 2.0, "t"), (3, 4)), Point(4, 6.0, "T"))
    equal(echo.move_point(Point(1, 2.0, None), [3, 4]), Point(4, 6.0, None))
    equal(
        echo.points([Point(i, i / 2, str(i)) for i in range(3)]),
        [Point(i, i / 2, str(i)) for i in (2, 1, 0)],
    )
    assert echo.Corner is Point
    equal(echo.first([echo.Corner(1, 2.0, "t")]), Point(1, 2.0, "t"))
    equal(echo.first([]), None)
    equal(echo.other_color(Color.RED), Color.DARK_GREEN)
    equal(
        echo.permissions(echo.Access.READ | echo.Access.ADMIN),
        echo.Access.READ | echo.Access.WRITE_ALL | echo.Access.ADMIN,
    )
    equal(echo.permissions(echo.Access(0)), echo.Access.WRITE_ALL)
    shapes = [
        echo.Shape_Circle(0.5),
        echo.Shape_Named(""),
        echo.Shape_Square(Point(1, 2.0, "s")),
        echo.Shape_Nothing(),
    ]
    doubled = [
        echo.Shape_Circle(1.0),
        echo.Shape_Named("!"),
        echo.Shape_Square(Point(-1, -2.0, None)),
        echo.Shape_Nothing(),
    ]
    equal(echo.shape_list(shapes), doubled)
    equal([echo.double_shape(shape) for shape in shapes], doubled)
    equal(echo.sort_names(("b", "a")), ["a", "b"])
    equal(echo.nested(None), Some(None))
    equal(echo.nested(Some(None)), Some(1))
    equal(echo.nested(Some(10)), None)
    equal(echo.results([Ok(1), Err("four")]), [Err("1"), Ok(4)])
    equal(echo.many(*"abcdefghi"), "a-b-c-d-e-f-g-h-i")
    equal(echo.lambda_(1), 2)
    equal(echo.nothing(), None)


def check_errors():
    equal(echo.divide(7, -2), -4)
    equal(raises(Err, echo.divide, 1, 0), Err("division by zero"))
    equal(echo.check(True), None)
    equal(raises(Err, echo.check, False), Err(None))

    raises(OverflowError, echo.lambda_, 2**32)
    raises(OverflowError, echo.lambda_, -1)
    raises(TypeError, echo.lambda_, "1")
    raises(TypeError, echo.text, b"bytes")
    raises(UnicodeEncodeError, echo.text, "\ud800")
    raises(ValueError, echo.next_char, "ab")
    raises(TypeError, echo.move_point, (1, 2.0, None), (3, 4))
    raises(ValueError, echo.move_point, Point(1, 2.0, None), (3,))
    raises(TypeError, echo.other_color, 0)
    raises(TypeError, echo.double_shape, echo.Shape_Circle)
    raises(TypeError, echo.nested, 1)
    raises(TypeError, echo.results, [1])


def check_async():
    equal(echo.wait(0.02), "True True")
    equal(echo.async_result(False), ["a", "", "c"])
    equal(raises(Err, echo.async_result, True), Err(Point(1, 2.5, "why")))


class Painter(exports.Painter):
    def mix(self, a):
        return Paint.GREEN if a is Paint.RED else Paint.RED


class Suite(exports.Suite):
    def run(self):
        try:
            # The second time finds values that were freed too early.
            for _ in range(2):
                check_values()
                check_errors()
                check_async()
        except Exception:
            raise Err(traceback.format_exc())
        return "passed"
