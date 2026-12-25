//! WIT types and their Component Model canonical ABI layout on wasm32.
//!
//! Used by the generator (bindgen.zig), on the build machine, and by
//! runtime.zig, inside the component.

const std = @import("std");

pub const max_flat_params = 16;
/// For calls to an imported `async func`.
pub const max_flat_async_params = 4;
pub const max_flat_results = 1;

pub const CoreType = enum { i32, i64, f32, f64 };

/// A Python class that the generator wrote for a WIT type.
pub const Class = struct {
    module: [:0]const u8,
    name: [:0]const u8,
    object: ?*anyopaque = null,
};

pub const Field = struct { name: [:0]const u8, type: *const Type };
pub const Case = struct { class: *Class, type: ?*const Type };
pub const Names = struct { class: *Class, count: u32 };

pub const Type = union(enum) {
    bool,
    u8,
    u16,
    u32,
    u64,
    s8,
    s16,
    s32,
    s64,
    f32,
    f64,
    char,
    string,
    list: *const Type,
    /// `wrapped` payloads use the Python class `Some`, because the payload
    /// can itself be None.
    option: struct { payload: *const Type, wrapped: bool },
    result: struct { ok: ?*const Type, err: ?*const Type },
    tuple: []const *const Type,
    record: struct { class: *Class, fields: []const Field },
    variant: []const Case,
    @"enum": Names,
    flags: Names,

    pub fn alignment(t: *const Type) usize {
        return switch (t.*) {
            .bool, .u8, .s8 => 1,
            .u16, .s16 => 2,
            .u32, .s32, .f32, .char, .string, .list => 4,
            .u64, .s64, .f64 => 8,
            .tuple => |items| blk: {
                var max: usize = 1;
                for (items) |item| max = @max(max, item.alignment());
                break :blk max;
            },
            .record => |r| blk: {
                var max: usize = 1;
                for (r.fields) |f| max = @max(max, f.type.alignment());
                break :blk max;
            },
            .option, .result, .variant => @max(t.discriminantSize(), t.payloadAlignment()),
            .@"enum" => t.discriminantSize(),
            .flags => t.size(),
        };
    }

    pub fn size(t: *const Type) usize {
        return switch (t.*) {
            .bool, .u8, .s8 => 1,
            .u16, .s16 => 2,
            .u32, .s32, .f32, .char => 4,
            .u64, .s64, .f64, .string, .list => 8,
            .tuple => |items| blk: {
                var layout: Layout = .{};
                for (items) |item| _ = layout.add(item);
                break :blk std.mem.alignForward(usize, layout.offset, t.alignment());
            },
            .record => |r| blk: {
                var layout: Layout = .{};
                for (r.fields) |f| _ = layout.add(f.type);
                break :blk std.mem.alignForward(usize, layout.offset, t.alignment());
            },
            .option, .result, .variant => blk: {
                var max: usize = 0;
                for (0..t.caseCount()) |i| {
                    if (t.casePayload(i)) |p| max = @max(max, p.size());
                }
                break :blk std.mem.alignForward(usize, t.payloadOffset() + max, t.alignment());
            },
            .@"enum" => t.discriminantSize(),
            .flags => |f| if (f.count <= 8) 1 else if (f.count <= 16) 2 else 4,
        };
    }

    pub fn caseCount(t: *const Type) usize {
        return switch (t.*) {
            .option, .result => 2,
            .variant => |cases| cases.len,
            .@"enum" => |e| e.count,
            else => unreachable,
        };
    }

    pub fn casePayload(t: *const Type, index: usize) ?*const Type {
        return switch (t.*) {
            .option => |o| if (index == 0) null else o.payload,
            .result => |r| if (index == 0) r.ok else r.err,
            .variant => |cases| cases[index].type,
            .@"enum" => null,
            else => unreachable,
        };
    }

    pub fn discriminantSize(t: *const Type) usize {
        const count = t.caseCount();
        return if (count <= 1 << 8) 1 else if (count <= 1 << 16) 2 else 4;
    }

    pub fn payloadOffset(t: *const Type) usize {
        return std.mem.alignForward(usize, t.discriminantSize(), t.payloadAlignment());
    }

    fn payloadAlignment(t: *const Type) usize {
        var max: usize = 1;
        for (0..t.caseCount()) |i| {
            if (t.casePayload(i)) |p| max = @max(max, p.alignment());
        }
        return max;
    }

    pub fn flatCount(t: *const Type) usize {
        return switch (t.*) {
            .string, .list => 2,
            .tuple => |items| blk: {
                var n: usize = 0;
                for (items) |item| n += item.flatCount();
                break :blk n;
            },
            .record => |r| blk: {
                var n: usize = 0;
                for (r.fields) |f| n += f.type.flatCount();
                break :blk n;
            },
            .option, .result, .variant => blk: {
                var max: usize = 0;
                for (0..t.caseCount()) |i| {
                    if (t.casePayload(i)) |p| max = @max(max, p.flatCount());
                }
                break :blk 1 + max;
            },
            else => 1,
        };
    }

    /// Append the core types that `t` flattens to.
    pub fn flatten(t: *const Type, gpa: std.mem.Allocator, out: *std.ArrayList(CoreType)) std.mem.Allocator.Error!void {
        switch (t.*) {
            .u64, .s64 => try out.append(gpa, .i64),
            .f32 => try out.append(gpa, .f32),
            .f64 => try out.append(gpa, .f64),
            .string, .list => try out.appendNTimes(gpa, .i32, 2),
            .tuple => |items| for (items) |item| try item.flatten(gpa, out),
            .record => |r| for (r.fields) |f| try f.type.flatten(gpa, out),
            .option, .result, .variant => {
                try out.append(gpa, .i32);
                const start = out.items.len;
                for (0..t.caseCount()) |i| {
                    const payload = t.casePayload(i) orelse continue;
                    var flat: std.ArrayList(CoreType) = .empty;
                    defer flat.deinit(gpa);
                    try payload.flatten(gpa, &flat);
                    for (flat.items, start..) |core, at| {
                        if (at < out.items.len) {
                            out.items[at] = join(out.items[at], core);
                        } else {
                            try out.append(gpa, core);
                        }
                    }
                }
            },
            else => try out.append(gpa, .i32),
        }
    }
};

fn join(a: CoreType, b: CoreType) CoreType {
    if (a == b) return a;
    if ((a == .i32 and b == .f32) or (a == .f32 and b == .i32)) return .i32;
    return .i64;
}

/// Places values one after another, as in a record.
pub const Layout = struct {
    offset: usize = 0,

    pub fn add(layout: *Layout, t: *const Type) usize {
        const at = std.mem.alignForward(usize, layout.offset, t.alignment());
        layout.offset = at + t.size();
        return at;
    }
};

test "layout and flattening of a joined variant" {
    const gpa = std.testing.allocator;
    var class: Class = .{ .module = "m", .name = "C" };
    const byte: Type = .u8;
    const double: Type = .f64;
    const single: Type = .f32;
    const string: Type = .string;
    const v: Type = .{ .variant = &.{
        .{ .class = &class, .type = &single },
        .{ .class = &class, .type = &string },
        .{ .class = &class, .type = &double },
        .{ .class = &class, .type = null },
    } };
    try std.testing.expectEqual(8, v.alignment());
    try std.testing.expectEqual(16, v.size());
    try std.testing.expectEqual(8, v.payloadOffset());

    var flat: std.ArrayList(CoreType) = .empty;
    defer flat.deinit(gpa);
    try v.flatten(gpa, &flat);
    try std.testing.expectEqualSlices(CoreType, &.{ .i32, .i64, .i32 }, flat.items);
    try std.testing.expectEqual(flat.items.len, v.flatCount());

    const r: Type = .{ .record = .{ .class = &class, .fields = &.{
        .{ .name = "a", .type = &byte },
        .{ .name = "b", .type = &double },
        .{ .name = "c", .type = &byte },
    } } };
    try std.testing.expectEqual(24, r.size());
}
