//! A Zig extension module, built into the component.

const std = @import("std");

const PyObject = opaque {};

const PyMethodDef = extern struct {
    name: ?[*:0]const u8 = null,
    meth: ?*const fn (?*PyObject, *PyObject) callconv(.c) ?*PyObject = null,
    flags: c_int = 0,
    doc: ?[*:0]const u8 = null,
};

const PyModuleDef = extern struct {
    ob_refcnt: isize = 1,
    ob_type: ?*anyopaque = null,
    m_init: ?*const fn () callconv(.c) ?*PyObject = null,
    m_index: isize = 0,
    m_copy: ?*PyObject = null,
    m_name: [*:0]const u8,
    m_doc: ?[*:0]const u8 = null,
    m_size: isize = 0,
    m_methods: ?[*]const PyMethodDef = null,
    m_slots: ?*anyopaque = null,
    m_traverse: ?*anyopaque = null,
    m_clear: ?*anyopaque = null,
    m_free: ?*anyopaque = null,
};

const METH_O = 0x0008;

extern fn PyModuleDef_Init(*PyModuleDef) ?*PyObject;
extern fn PyBytes_AsStringAndSize(*PyObject, *[*]const u8, *isize) c_int;
extern fn PyLong_FromUnsignedLong(c_ulong) ?*PyObject;

fn crc32(_: ?*PyObject, data: *PyObject) callconv(.c) ?*PyObject {
    var ptr: [*]const u8 = undefined;
    var len: isize = undefined;
    if (PyBytes_AsStringAndSize(data, &ptr, &len) < 0) return null;
    return PyLong_FromUnsignedLong(std.hash.Crc32.hash(ptr[0..@intCast(len)]));
}

const methods = [_]PyMethodDef{
    .{ .name = "crc32", .meth = crc32, .flags = METH_O, .doc = "CRC-32 of some bytes." },
    .{},
};

var module: PyModuleDef = .{ .m_name = "checksum", .m_methods = &methods };

export fn PyInit_checksum() ?*PyObject {
    return PyModuleDef_Init(&module);
}
