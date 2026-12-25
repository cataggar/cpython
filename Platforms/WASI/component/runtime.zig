//! Converts between WIT values and Python objects, following the Component
//! Model canonical ABI, and calls into and out of the app.
//!
//! The host allocates the strings and lists it passes in with cabi_realloc.
//! They are freed as soon as they have been copied into a Python object.

const std = @import("std");
const abi = @import("abi");

const Type = abi.Type;

pub const PyObject = opaque {};
const Error = error{ Python, OutOfMemory };

extern fn Py_IncRef(?*PyObject) void;
extern fn Py_DecRef(?*PyObject) void;
extern fn PyErr_Occurred() ?*PyObject;
extern fn PyErr_Print() void;
extern fn PyErr_Clear() void;
extern fn PyErr_NoMemory() ?*PyObject;
extern fn PyErr_SetString(*PyObject, [*:0]const u8) void;
extern fn PyErr_SetObject(*PyObject, *PyObject) void;
extern fn PyErr_Format(*PyObject, [*:0]const u8, ...) ?*PyObject;
extern fn PyErr_GetRaisedException() ?*PyObject;
extern fn PyErr_SetRaisedException(?*PyObject) void;
extern fn PyImport_ImportModule([*:0]const u8) ?*PyObject;
extern fn PyObject_GetAttrString(*PyObject, [*:0]const u8) ?*PyObject;
extern fn PyObject_CallNoArgs(*PyObject) ?*PyObject;
extern fn PyObject_CallObject(*PyObject, ?*PyObject) ?*PyObject;
extern fn PyObject_IsInstance(*PyObject, *PyObject) c_int;
extern fn PyObject_IsTrue(*PyObject) c_int;
extern fn PyNumber_Index(*PyObject) ?*PyObject;
extern fn PyLong_FromLongLong(i64) ?*PyObject;
extern fn PyLong_FromUnsignedLongLong(u64) ?*PyObject;
extern fn PyLong_AsLongLong(*PyObject) i64;
extern fn PyLong_AsUnsignedLongLong(*PyObject) u64;
extern fn PyBool_FromLong(c_long) *PyObject;
extern fn PyFloat_FromDouble(f64) ?*PyObject;
extern fn PyFloat_AsDouble(*PyObject) f64;
extern fn PyUnicode_DecodeUTF8([*]const u8, isize, ?[*:0]const u8) ?*PyObject;
extern fn PyUnicode_AsUTF8AndSize(*PyObject, *isize) ?[*]const u8;
extern fn PyUnicode_FromOrdinal(c_int) ?*PyObject;
extern fn PyUnicode_ReadChar(*PyObject, isize) u32;
extern fn PyUnicode_GetLength(*PyObject) isize;
extern fn PyBytes_FromStringAndSize(?[*]const u8, isize) ?*PyObject;
extern fn PyBytes_FromObject(*PyObject) ?*PyObject;
extern fn PyBytes_AsStringAndSize(*PyObject, *[*]const u8, *isize) c_int;
extern fn PyList_New(isize) ?*PyObject;
extern fn PyList_SetItem(*PyObject, isize, *PyObject) c_int;
extern fn PyTuple_New(isize) ?*PyObject;
extern fn PyTuple_SetItem(*PyObject, isize, *PyObject) c_int;
extern fn PyTuple_GetItem(*PyObject, isize) ?*PyObject;
extern fn PyTuple_Size(*PyObject) isize;
extern fn PySequence_Tuple(*PyObject) ?*PyObject;
extern fn PySys_GetObject([*:0]const u8) ?*PyObject;
extern fn PyObject_CallMethod(*PyObject, [*:0]const u8, ?[*:0]const u8, ...) ?*PyObject;
extern fn PyGILState_Ensure() c_int;
extern fn PyGILState_Release(c_int) void;
extern fn PyEval_SaveThread() ?*anyopaque;
extern fn PyEval_RestoreThread(?*anyopaque) void;

extern var _Py_NoneStruct: PyObject;
extern var PyExc_TypeError: *PyObject;
extern var PyExc_ValueError: *PyObject;
extern var PyExc_OverflowError: *PyObject;
extern var PyExc_IndexError: *PyObject;

/// In init.c. Starts Python on the first call and returns the app module.
extern fn component_app() ?*PyObject;
extern fn component_fail([*:0]const u8) noreturn;

extern fn cabi_realloc(?*anyopaque, usize, usize, usize) ?*anyopaque;

fn none() *PyObject {
    return &_Py_NoneStruct;
}

fn check(object: ?*PyObject) Error!*PyObject {
    return object orelse error.Python;
}

fn checkInt(result: c_int) Error!void {
    if (result < 0) return error.Python;
}

fn freeHost(address: usize, len: usize, alignment: usize) void {
    if (len != 0) _ = cabi_realloc(@ptrFromInt(address), len, alignment, 0);
}

var some_class: abi.Class = .{ .module = "wit_world.types", .name = "Some" };
var ok_class: abi.Class = .{ .module = "wit_world.types", .name = "Ok" };
var err_class: abi.Class = .{ .module = "wit_world.types", .name = "Err" };

/// Borrowed.
fn classObject(class: *abi.Class) Error!*PyObject {
    if (class.object) |object| return @ptrCast(object);
    const module = try check(PyImport_ImportModule(class.module));
    defer Py_DecRef(module);
    const object = try check(PyObject_GetAttrString(module, class.name));
    class.object = object;
    return object;
}

/// Steals `payload`.
fn construct(class: *abi.Class, payload: ?*PyObject) Error!*PyObject {
    const args = PyTuple_New(if (payload == null) 0 else 1) orelse {
        Py_DecRef(payload);
        return error.Python;
    };
    defer Py_DecRef(args);
    if (payload) |p| try checkInt(PyTuple_SetItem(args, 0, p));
    return check(PyObject_CallObject(try classObject(class), args));
}

// ---------------------------------------------------------------------------
// Core values are passed around as raw bits, zero-extended to 64 bits. That
// makes the conversions for joined variant payloads no-ops.
// ---------------------------------------------------------------------------

pub fn bits(value: anytype) u64 {
    return switch (@TypeOf(value)) {
        i32, f32 => @as(u32, @bitCast(value)),
        i64, f64 => @bitCast(value),
        else => comptime unreachable,
    };
}

pub fn fromBits(comptime T: type, raw: u64) T {
    return switch (T) {
        i32, f32 => @bitCast(@as(u32, @truncate(raw))),
        i64, f64 => @bitCast(raw),
        else => comptime unreachable,
    };
}

fn scalarFromBits(t: *const Type, raw: u64) Error!*PyObject {
    return check(switch (t.*) {
        .bool => PyBool_FromLong(@intFromBool(raw & 0xff != 0)),
        .u8 => PyLong_FromUnsignedLongLong(@as(u8, @truncate(raw))),
        .u16 => PyLong_FromUnsignedLongLong(@as(u16, @truncate(raw))),
        .u32 => PyLong_FromUnsignedLongLong(@as(u32, @truncate(raw))),
        .u64 => PyLong_FromUnsignedLongLong(raw),
        .s8 => PyLong_FromLongLong(@as(i8, @bitCast(@as(u8, @truncate(raw))))),
        .s16 => PyLong_FromLongLong(@as(i16, @bitCast(@as(u16, @truncate(raw))))),
        .s32 => PyLong_FromLongLong(@as(i32, @bitCast(@as(u32, @truncate(raw))))),
        .s64 => PyLong_FromLongLong(@bitCast(raw)),
        .f32 => PyFloat_FromDouble(fromBits(f32, raw)),
        .f64 => PyFloat_FromDouble(fromBits(f64, raw)),
        .char => PyUnicode_FromOrdinal(@intCast(@as(u32, @truncate(raw)))),
        .@"enum", .flags => |x| return construct(x.class, try check(PyLong_FromUnsignedLongLong(raw))),
        else => unreachable,
    });
}

fn scalarToBits(t: *const Type, object: *PyObject) Error!u64 {
    return switch (t.*) {
        .bool => blk: {
            const truth = PyObject_IsTrue(object);
            try checkInt(truth);
            break :blk @intCast(truth);
        },
        .u8 => unsigned(u8, object),
        .u16 => unsigned(u16, object),
        .u32 => unsigned(u32, object),
        .u64 => unsigned(u64, object),
        .s8 => signed(i8, object),
        .s16 => signed(i16, object),
        .s32 => signed(i32, object),
        .s64 => signed(i64, object),
        .f32 => bits(@as(f32, @floatCast(try float(object)))),
        .f64 => bits(try float(object)),
        .char => blk: {
            const len = PyUnicode_GetLength(object);
            if (len < 0) return error.Python;
            if (len != 1) return raise(PyExc_ValueError, "a WIT char needs a string with one character");
            const char = PyUnicode_ReadChar(object, 0);
            if (char >= 0xd800 and char < 0xe000) return raise(PyExc_ValueError, "a WIT char cannot be a surrogate");
            break :blk char;
        },
        .@"enum", .flags => |x| blk: {
            try expectInstance(object, x.class);
            const value = try check(PyObject_GetAttrString(object, "value"));
            defer Py_DecRef(value);
            break :blk unsigned(u32, value);
        },
        else => unreachable,
    };
}

fn raise(exception: *PyObject, message: [*:0]const u8) Error {
    PyErr_SetString(exception, message);
    return error.Python;
}

fn unsigned(comptime T: type, object: *PyObject) Error!u64 {
    const index = try check(PyNumber_Index(object));
    defer Py_DecRef(index);
    const value = PyLong_AsUnsignedLongLong(index);
    if (value == std.math.maxInt(u64) and PyErr_Occurred() != null) return error.Python;
    if (value > std.math.maxInt(T)) return outOfRange(T, index);
    return value;
}

fn signed(comptime T: type, object: *PyObject) Error!u64 {
    const index = try check(PyNumber_Index(object));
    defer Py_DecRef(index);
    const value = PyLong_AsLongLong(index);
    if (value == -1 and PyErr_Occurred() != null) return error.Python;
    if (value < std.math.minInt(T) or value > std.math.maxInt(T)) return outOfRange(T, index);
    return if (T == i64) @bitCast(value) else @as(u32, @bitCast(@as(i32, @intCast(value))));
}

fn outOfRange(comptime T: type, value: *PyObject) Error {
    const name = comptime (if (@typeInfo(T).int.signedness == .signed) "s" else "u") ++ std.fmt.comptimePrint("{d}", .{@bitSizeOf(T)});
    _ = PyErr_Format(PyExc_OverflowError, "%R does not fit in a WIT " ++ name, value);
    return error.Python;
}

fn float(object: *PyObject) Error!f64 {
    const value = PyFloat_AsDouble(object);
    if (value == -1 and PyErr_Occurred() != null) return error.Python;
    return value;
}

fn expectInstance(object: *PyObject, class: *abi.Class) Error!void {
    if (!try isInstance(object, class)) {
        _ = PyErr_Format(PyExc_TypeError, "expected %s, not %T", class.name.ptr, object);
        return error.Python;
    }
}

fn isInstance(object: *PyObject, class: *abi.Class) Error!bool {
    const result = PyObject_IsInstance(object, try classObject(class));
    try checkInt(result);
    return result != 0;
}

// ---------------------------------------------------------------------------
// WIT to Python
// ---------------------------------------------------------------------------

/// Reads core values that were passed as parameters or as a result.
const FlatReader = struct {
    values: []const u64,

    fn next(reader: *FlatReader) u64 {
        defer reader.values = reader.values[1..];
        return reader.values[0];
    }

    fn lift(reader: *FlatReader, t: *const Type) Error!*PyObject {
        switch (t.*) {
            .string => {
                const address: usize = @intCast(reader.next());
                return liftString(address, @intCast(reader.next()));
            },
            .list => |item| {
                const address: usize = @intCast(reader.next());
                return liftList(item, address, @intCast(reader.next()));
            },
            .tuple, .record => return liftFields(t, reader),
            .option, .result, .variant => {
                const case: usize = @intCast(reader.next());
                const after = reader.values[t.flatCount() - 1 ..];
                defer reader.values = after;
                return liftCase(t, case, reader);
            },
            else => return scalarFromBits(t, reader.next()),
        }
    }
};

/// Reads values from linear memory.
const MemoryReader = struct {
    layout: abi.Layout = .{},
    base: usize,

    fn lift(reader: *MemoryReader, t: *const Type) Error!*PyObject {
        return load(t, reader.base + reader.layout.add(t));
    }
};

fn load(t: *const Type, address: usize) Error!*PyObject {
    switch (t.*) {
        .string => return liftString(read(u32, address), read(u32, address + 4)),
        .list => |item| return liftList(item, read(u32, address), read(u32, address + 4)),
        .tuple, .record => {
            var reader: MemoryReader = .{ .base = address };
            return liftFields(t, &reader);
        },
        .option, .result, .variant => {
            var reader: MemoryReader = .{ .base = address + t.payloadOffset() };
            return liftCase(t, readSized(address, t.discriminantSize()), &reader);
        },
        else => return scalarFromBits(t, readSized(address, t.size())),
    }
}

fn read(comptime T: type, address: usize) T {
    return @as(*const T, @ptrFromInt(address)).*;
}

fn readSized(address: usize, size: usize) u64 {
    return switch (size) {
        1 => read(u8, address),
        2 => read(u16, address),
        4 => read(u32, address),
        8 => read(u64, address),
        else => unreachable,
    };
}

fn liftString(address: usize, len: usize) Error!*PyObject {
    defer freeHost(address, len, 1);
    const ptr: [*]const u8 = if (len == 0) "" else @ptrFromInt(address);
    return check(PyUnicode_DecodeUTF8(ptr, @intCast(len), null));
}

fn liftList(item: *const Type, address: usize, len: usize) Error!*PyObject {
    const size = item.size();
    defer freeHost(address, len * size, item.alignment());
    if (item.* == .u8) {
        const ptr: [*]const u8 = if (len == 0) "" else @ptrFromInt(address);
        return check(PyBytes_FromStringAndSize(ptr, @intCast(len)));
    }
    const list = try check(PyList_New(@intCast(len)));
    errdefer Py_DecRef(list);
    for (0..len) |i| {
        try checkInt(PyList_SetItem(list, @intCast(i), try load(item, address + i * size)));
    }
    return list;
}

fn liftFields(t: *const Type, reader: anytype) Error!*PyObject {
    const count = switch (t.*) {
        .tuple => |items| items.len,
        .record => |r| r.fields.len,
        else => unreachable,
    };
    const tuple = try check(PyTuple_New(@intCast(count)));
    errdefer Py_DecRef(tuple);
    for (0..count) |i| {
        const field = switch (t.*) {
            .tuple => |items| items[i],
            .record => |r| r.fields[i].type,
            else => unreachable,
        };
        try checkInt(PyTuple_SetItem(tuple, @intCast(i), try reader.lift(field)));
    }
    if (t.* == .tuple) return tuple;
    const object = try check(PyObject_CallObject(try classObject(t.record.class), tuple));
    Py_DecRef(tuple);
    return object;
}

fn liftCase(t: *const Type, raw_case: u64, reader: anytype) Error!*PyObject {
    const case: usize = @intCast(raw_case);
    if (case >= t.caseCount()) return raise(PyExc_ValueError, "invalid WIT variant");
    const payload: ?*PyObject = if (t.casePayload(case)) |p| try reader.lift(p) else null;
    switch (t.*) {
        .option => |o| {
            const value = payload orelse {
                Py_IncRef(none());
                return none();
            };
            return if (o.wrapped) construct(&some_class, value) else value;
        },
        .result => {
            if (payload == null) Py_IncRef(none());
            return construct(if (case == 0) &ok_class else &err_class, payload orelse none());
        },
        .variant => |cases| return construct(cases[case].class, payload),
        else => unreachable,
    }
}

// ---------------------------------------------------------------------------
// Python to WIT
// ---------------------------------------------------------------------------

/// Collects core values to pass as parameters or as a result.
const FlatWriter = struct {
    values: []u64,
    len: usize = 0,
    arena: std.mem.Allocator,

    fn append(writer: *FlatWriter, value: u64) void {
        writer.values[writer.len] = value;
        writer.len += 1;
    }

    fn lower(writer: *FlatWriter, t: *const Type, object: *PyObject) Error!void {
        switch (t.*) {
            .string, .list => {
                const address, const len = try lowerBuffer(t, object, writer.arena);
                writer.append(address);
                writer.append(len);
            },
            .tuple, .record => try lowerFields(t, object, writer),
            .option, .result, .variant => {
                const end = writer.len + t.flatCount();
                const case, const payload = try selectCase(t, object);
                defer Py_DecRef(payload);
                writer.append(case);
                if (t.casePayload(case)) |p| try writer.lower(p, payload.?);
                while (writer.len < end) writer.append(0);
            },
            else => writer.append(try scalarToBits(t, object)),
        }
    }
};

const MemoryWriter = struct {
    layout: abi.Layout = .{},
    base: usize,
    arena: std.mem.Allocator,

    fn lower(writer: *MemoryWriter, t: *const Type, object: *PyObject) Error!void {
        return store(t, object, writer.base + writer.layout.add(t), writer.arena);
    }
};

fn store(t: *const Type, object: *PyObject, address: usize, arena: std.mem.Allocator) Error!void {
    switch (t.*) {
        .string, .list => {
            const buffer, const len = try lowerBuffer(t, object, arena);
            write(u32, address, @intCast(buffer));
            write(u32, address + 4, @intCast(len));
        },
        .tuple, .record => {
            var writer: MemoryWriter = .{ .base = address, .arena = arena };
            try lowerFields(t, object, &writer);
        },
        .option, .result, .variant => {
            const case, const payload = try selectCase(t, object);
            defer Py_DecRef(payload);
            writeSized(address, t.discriminantSize(), case);
            if (t.casePayload(case)) |p| try store(p, payload.?, address + t.payloadOffset(), arena);
        },
        else => writeSized(address, t.size(), try scalarToBits(t, object)),
    }
}

fn write(comptime T: type, address: usize, value: T) void {
    @as(*T, @ptrFromInt(address)).* = value;
}

fn writeSized(address: usize, size: usize, value: u64) void {
    switch (size) {
        1 => write(u8, address, @truncate(value)),
        2 => write(u16, address, @truncate(value)),
        4 => write(u32, address, @truncate(value)),
        8 => write(u64, address, value),
        else => unreachable,
    }
}

/// Copies a string or list into the arena, and returns its address and length.
fn lowerBuffer(t: *const Type, object: *PyObject, arena: std.mem.Allocator) Error!struct { usize, usize } {
    if (t.* == .string) {
        var len: isize = undefined;
        const ptr = PyUnicode_AsUTF8AndSize(object, &len) orelse return error.Python;
        return slice(try arena.dupe(u8, ptr[0..@intCast(len)]));
    }
    const item = t.list;
    if (item.* == .u8) {
        const bytes = try check(PyBytes_FromObject(object));
        defer Py_DecRef(bytes);
        var ptr: [*]const u8 = undefined;
        var len: isize = undefined;
        try checkInt(PyBytes_AsStringAndSize(bytes, &ptr, &len));
        return slice(try arena.dupe(u8, ptr[0..@intCast(len)]));
    }
    const items = try check(PySequence_Tuple(object));
    defer Py_DecRef(items);
    const count: usize = @intCast(PyTuple_Size(items));
    if (count == 0) return .{ empty_address, 0 };
    const size = item.size();
    const buffer = try arena.alignedAlloc(u8, .@"8", count * size);
    for (0..count) |i| {
        try store(item, try check(PyTuple_GetItem(items, @intCast(i))), @intFromPtr(buffer.ptr) + i * size, arena);
    }
    return .{ @intFromPtr(buffer.ptr), count };
}

fn slice(buffer: []const u8) struct { usize, usize } {
    return .{ if (buffer.len == 0) empty_address else @intFromPtr(buffer.ptr), buffer.len };
}

/// Even an empty string or list needs an aligned address inside memory, which
/// an empty Zig slice does not have.
const empty_address = 8;

fn lowerFields(t: *const Type, object: *PyObject, writer: anytype) Error!void {
    switch (t.*) {
        .tuple => |items| {
            const tuple = try check(PySequence_Tuple(object));
            defer Py_DecRef(tuple);
            if (PyTuple_Size(tuple) != @as(isize, @intCast(items.len))) {
                _ = PyErr_Format(PyExc_ValueError, "expected %zd items, not %R", @as(isize, @intCast(items.len)), object);
                return error.Python;
            }
            for (items, 0..) |item, i| {
                try writer.lower(item, try check(PyTuple_GetItem(tuple, @intCast(i))));
            }
        },
        .record => |r| {
            try expectInstance(object, r.class);
            for (r.fields) |field| {
                const value = try check(PyObject_GetAttrString(object, field.name));
                defer Py_DecRef(value);
                try writer.lower(field.type, value);
            }
        },
        else => unreachable,
    }
}

/// Finds which case `object` is, and returns a new reference to its payload.
fn selectCase(t: *const Type, object: *PyObject) Error!struct { usize, ?*PyObject } {
    switch (t.*) {
        .option => |o| {
            if (object == none()) return .{ 0, null };
            if (o.wrapped) {
                try expectInstance(object, &some_class);
                return .{ 1, try check(PyObject_GetAttrString(object, "value")) };
            }
            Py_IncRef(object);
            return .{ 1, object };
        },
        .result => {
            const case: usize = if (try isInstance(object, &ok_class)) 0 else 1;
            if (case == 1) try expectInstance(object, &err_class);
            return .{ case, try check(PyObject_GetAttrString(object, "value")) };
        },
        .variant => |cases| {
            for (cases, 0..) |case, i| {
                if (!try isInstance(object, case.class)) continue;
                if (case.type == null) return .{ i, null };
                return .{ i, try check(PyObject_GetAttrString(object, "value")) };
            }
            _ = PyErr_Format(PyExc_TypeError, "%T is not a case of this WIT variant", object);
            return error.Python;
        },
        else => unreachable,
    }
}

// ---------------------------------------------------------------------------
// Calls
// ---------------------------------------------------------------------------

pub const Function = struct {
    /// The class in the app that implements an export.
    class: ?*Implementation = null,
    name: [:0]const u8,
    params: []const *const Type,
    result: ?*const Type,
    is_async: bool = false,

    fn paramCount(function: *const Function) usize {
        var n: usize = 0;
        for (function.params) |p| n += p.flatCount();
        return n;
    }

    /// The function returns `result<_, _>`, which Python code sees as a
    /// plain return value or a raised Err.
    fn raises(function: *const Function) bool {
        return if (function.result) |r| r.* == .result else false;
    }
};

pub const Implementation = struct {
    name: [:0]const u8,
    object: ?*PyObject = null,

    /// Borrowed.
    fn get(implementation: *Implementation, app: *PyObject) Error!*PyObject {
        if (implementation.object) |object| return object;
        const class = try check(PyObject_GetAttrString(app, implementation.name));
        defer Py_DecRef(class);
        const object = try check(PyObject_CallNoArgs(class));
        implementation.object = object;
        return object;
    }
};

/// A call from the host to an exported function.
pub const Export = struct {
    arena: std.heap.ArenaAllocator,

    pub fn init() Export {
        return .{ .arena = .init(std.heap.c_allocator) };
    }

    pub fn deinit(call: *Export) void {
        call.arena.deinit();
    }

    /// Call the app and write the result as core values.
    pub fn flat(call: *Export, function: *const Function, args: []const u64, out: []u64) void {
        const app = component_app() orelse fail(function);
        const gil = PyGILState_Ensure();
        defer PyGILState_Release(gil);
        call.run(function, app, args, out) catch |err| failWith(function, err);
        flushOutput();
    }

    fn run(call: *Export, function: *const Function, app: *PyObject, args: []const u64, out: []u64) Error!void {
        const value = try invoke(function, app, args);
        defer Py_DecRef(value);
        const result = function.result orelse return;
        var writer: FlatWriter = .{ .values = out, .arena = call.arena.allocator() };
        try writer.lower(result, value);
    }

    /// Call the app, store the result in memory, and return its address.
    pub fn indirect(call: *Export, function: *const Function, args: []const u64) usize {
        const app = component_app() orelse fail(function);
        const gil = PyGILState_Ensure();
        defer PyGILState_Release(gil);
        const result = call.runIndirect(function, app, args) catch |err| failWith(function, err);
        flushOutput();
        return result;
    }

    fn runIndirect(call: *Export, function: *const Function, app: *PyObject, args: []const u64) Error!usize {
        const value = try invoke(function, app, args);
        defer Py_DecRef(value);
        const arena = call.arena.allocator();
        const result = function.result.?;
        const buffer = try arena.alignedAlloc(u8, .@"8", result.size());
        try store(result, value, @intFromPtr(buffer.ptr), arena);
        return @intFromPtr(buffer.ptr);
    }
};

/// The result of a synchronous export has to stay in memory until the host
/// calls the matching cabi_post function.
pub fn exportIndirect(function: *const Function, args: []const u64) i32 {
    const kept = std.heap.c_allocator.create(Kept) catch fail(function);
    kept.call = .init();
    kept.address = kept.call.indirect(function, args);
    kept.next = kept_results;
    kept_results = kept;
    return @bitCast(@as(u32, @intCast(kept.address)));
}

pub fn freeResult(result: i32) void {
    var link = &kept_results;
    while (link.*) |kept| : (link = &kept.next) {
        if (kept.address != @as(u32, @bitCast(result))) continue;
        link.* = kept.next;
        kept.call.deinit();
        std.heap.c_allocator.destroy(kept);
        return;
    }
}

const Kept = struct { call: Export, address: usize, next: ?*Kept };
var kept_results: ?*Kept = null;

/// Returns the value to lower, which is an Ok or an Err if the WIT function
/// returns a result.
fn invoke(function: *const Function, app: *PyObject, args: []const u64) Error!*PyObject {
    const tuple = try liftParams(function, args);
    defer Py_DecRef(tuple);
    const method = try check(PyObject_GetAttrString(try function.class.?.get(app), function.name));
    defer Py_DecRef(method);
    const value = PyObject_CallObject(method, tuple);
    if (!function.raises()) return check(value);
    if (value) |v| return construct(&ok_class, v);

    const exception = PyErr_GetRaisedException().?;
    if (isInstance(exception, &err_class) catch false) return exception;
    PyErr_SetRaisedException(exception);
    return error.Python;
}

fn liftParams(function: *const Function, args: []const u64) Error!*PyObject {
    const params: Type = .{ .tuple = function.params };
    if (function.paramCount() <= abi.max_flat_params) {
        var reader: FlatReader = .{ .values = args };
        return reader.lift(&params);
    }
    const start: usize = @intCast(args[0]);
    defer freeHost(start, params.size(), params.alignment());
    return load(&params, start);
}

/// WASI has no way to report a Python exception from an export, so print it
/// and trap.
fn fail(function: *const Function) noreturn {
    component_fail(function.name);
}

fn failWith(function: *const Function, err: Error) noreturn {
    if (err == error.OutOfMemory) _ = PyErr_NoMemory();
    PyErr_Print();
    flushOutput();
    fail(function);
}

fn flushOutput() void {
    for ([_][*:0]const u8{ "stdout", "stderr" }) |name| {
        const file = PySys_GetObject(name) orelse continue;
        if (file == none()) continue;
        if (PyObject_CallMethod(file, "flush", null)) |r| Py_DecRef(r) else PyErr_Clear();
    }
}

pub const Import = struct {
    function: Function,
    /// Takes the core parameters, and returns the core result if there is one.
    call: *const fn (args: []const u64) u64,
};

/// Wait for a call to an imported `async func` to return.
pub const wait = std.os.wasi.p3.awaitAsyncCall;

/// Implements `_wit_component.call(index, args)`, which the generated Python
/// functions for imports use.
pub fn callImport(imports: []const Import, index: usize, args: *PyObject) ?*PyObject {
    if (index >= imports.len) {
        PyErr_SetString(PyExc_IndexError, "no such import");
        return null;
    }
    return tryImport(&imports[index], args) catch |err| {
        if (err == error.OutOfMemory) _ = PyErr_NoMemory();
        return null;
    };
}

fn tryImport(import: *const Import, args: *PyObject) Error!*PyObject {
    const function = &import.function;
    var arena_state: std.heap.ArenaAllocator = .init(std.heap.c_allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var flat: [abi.max_flat_params + 1]u64 = undefined;
    const params: Type = .{ .tuple = function.params };
    var count = function.paramCount();
    const max: usize = if (function.is_async) abi.max_flat_async_params else abi.max_flat_params;
    if (count <= max) {
        var writer: FlatWriter = .{ .values = &flat, .arena = arena };
        try writer.lower(&params, args);
    } else {
        const buffer = try arena.alignedAlloc(u8, .@"8", params.size());
        try store(&params, args, @intFromPtr(buffer.ptr), arena);
        flat[0] = @intFromPtr(buffer.ptr);
        count = 1;
    }

    const indirect = if (function.result) |r| function.is_async or r.flatCount() > abi.max_flat_results else false;
    if (indirect) {
        const buffer = try arena.alignedAlloc(u8, .@"8", function.result.?.size());
        flat[count] = @intFromPtr(buffer.ptr);
        count += 1;
    }

    const thread = PyEval_SaveThread();
    const returned = import.call(flat[0..count]);
    PyEval_RestoreThread(thread);

    const result = function.result orelse {
        Py_IncRef(none());
        return none();
    };
    const value = if (indirect) try load(result, @intCast(flat[count - 1])) else blk: {
        var reader: FlatReader = .{ .values = &.{returned} };
        break :blk try reader.lift(result);
    };
    if (!function.raises()) return value;

    defer Py_DecRef(value);
    if (try isInstance(value, &err_class)) {
        PyErr_SetObject(try classObject(&err_class), value);
        return error.Python;
    }
    return check(PyObject_GetAttrString(value, "value"));
}
