//! Makes a Python visual run where there is no WASI, as on https://wazig.dev/:
//!
//!     wazig run pack.zig -- <in.wasm> <out.wasm>
//!
//! The input is a component that `wazig build component` in CPython made for
//! the world `wazig:visual/visual-generator`. It imports WASI, although a
//! visual hardly uses it. The output has the same Python in it, next to a
//! small module that answers the calls to WASI. It imports only the types of
//! `wazig:visual`, and has the plain structure of the visuals written in Zig,
//! without a component inside of the component. The page needs both.

const std = @import("std");
const Io = std.Io;
const Writer = Io.Writer;
const Allocating = Writer.Allocating;

const core_header = "\x00asm\x01\x00\x00\x00";
const component_header = "\x00asm\x0d\x00\x01\x00";

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 3) std.process.fatal("usage: pack <in.wasm> <out.wasm>", .{});
    const input = try Io.Dir.cwd().readFileAlloc(init.io, args[1], arena, .limited(1 << 28));
    const output = pack(arena, input) catch |err| switch (err) {
        error.OutOfMemory, error.WriteFailed => return err,
        else => std.process.fatal("{s} is not a visual that CPython's build made: {t}", .{ args[1], err }),
    };
    try Io.Dir.cwd().writeFile(init.io, .{ .sub_path = args[2], .data = output });
}

fn pack(arena: std.mem.Allocator, input: []const u8) ![]const u8 {
    if (!std.mem.startsWith(u8, input, component_header)) return error.NotAComponent;
    var python: []const u8 = "";
    var types: []const u8 = "";
    var last_types: []const u8 = "";
    var package: []const u8 = "";
    var version: []const u8 = "";
    var r: Io.Reader = .fixed(input[component_header.len..]);
    while (r.bufferedLen() > 0) {
        const id = try r.takeByte();
        const body = try r.take(try r.takeLeb128(u32));
        switch (id) {
            // Python is by far the largest module.
            1 => if (body.len > python.len) {
                python = body;
            },
            7 => last_types = body,
            10 => {
                var import: Io.Reader = .fixed(body);
                if (try import.takeLeb128(u32) != 1) return error.UnknownStructure;
                _ = try import.takeByte();
                const name = try import.take(try import.takeLeb128(u32));
                package, const rest = std.mem.cut(u8, name, "/types@") orelse continue;
                if (!std.mem.endsWith(u8, package, ":visual")) continue;
                version = rest;
                types = last_types;
            },
            else => {},
        }
    }
    if (types.len == 0) return error.NoVisualTypes;
    const interface = try std.fmt.allocPrint(arena, "{s}/source@{s}", .{ package, version });
    const module = try Module.parse(arena, python);

    var out: Allocating = .init(arena);
    const w = &out.writer;
    try w.writeAll(component_header);
    var s: Allocating = .init(arena);

    // The types of the visual, which have to be imported to have names.
    try section(w, 7, types);
    try s.writer.writeAll(&.{ 1, 0 });
    try string(&s.writer, try std.fmt.allocPrint(arena, "{s}/types@{s}", .{ package, version }));
    try s.writer.writeAll(&.{ 0x05, 0 });
    try flush(w, 10, &s);

    try section(w, 1, try module.withoutMemory(arena));
    try section(w, 1, try module.answers(arena));
    // Calls Python's _initialize.
    try section(w, 1, core_header ++ "\x01\x04\x01\x60\x00\x00" ++ "\x02\x05\x01\x00\x00\x00\x00" ++ "\x08\x01\x00");

    // Core instance 0 has the answers. Then follows one for each module that
    // Python imports from, and one with the memory.
    try s.writer.writeAll(&.{ 1, 0x00, 1, 0 });
    try flush(w, 2, &s);
    const count: u32 = @intCast(module.imports.len);
    try s.writer.writeUleb128(count + 1);
    for (0..count) |i| {
        try s.writer.writeAll(&.{ 0x00, 0x00, 0x01, 0 });
        var buffer: [10]u8 = undefined;
        try string(&s.writer, try std.fmt.bufPrint(&buffer, "{d}", .{i}));
    }
    try s.writer.writeAll(&.{ 0x00, 0x02, 0x01, 0 });
    try string(&s.writer, "memory");
    try flush(w, 6, &s);

    var modules: std.array_hash_map.String(void) = .empty;
    for (module.imports) |import| try modules.put(arena, import.module, {});
    const names = modules.keys();
    try s.writer.writeUleb128(names.len + 2);
    for (names) |name| {
        try s.writer.writeByte(0x01);
        var functions: u32 = 0;
        for (module.imports) |import| functions += @intFromBool(std.mem.eql(u8, import.module, name));
        try s.writer.writeUleb128(functions);
        for (module.imports, 0..) |import, i| {
            if (!std.mem.eql(u8, import.module, name)) continue;
            try string(&s.writer, import.name);
            try s.writer.writeByte(0x00);
            try s.writer.writeUleb128(i);
        }
    }
    try s.writer.writeAll(&.{ 0x01, 1 });
    try string(&s.writer, "memory");
    try s.writer.writeAll(&.{ 0x02, 0 });
    // Python itself.
    try s.writer.writeAll(&.{ 0x00, 0 });
    try s.writer.writeUleb128(names.len + 1);
    for (names, 1..) |name, i| {
        try string(&s.writer, name);
        try s.writer.writeByte(0x12);
        try s.writer.writeUleb128(i);
    }
    try string(&s.writer, memory_module);
    try s.writer.writeByte(0x12);
    try s.writer.writeUleb128(names.len + 1);
    try flush(w, 2, &s);
    const instance = names.len + 2;

    // The functions of Python, numbered after the answers.
    const functions = [_][]const u8{ "describe", "render-vector", "render-pixels" };
    try s.writer.writeUleb128(2 + 2 * functions.len);
    for ([_][]const u8{ "cabi_realloc", "_initialize" }) |name| try alias(&s.writer, instance, name);
    for (functions) |name| {
        try alias(&s.writer, instance, try std.fmt.allocPrint(arena, "{s}#{s}", .{ interface, name }));
        try alias(&s.writer, instance, try std.fmt.allocPrint(arena, "cabi_post_{s}#{s}", .{ interface, name }));
    }
    try flush(w, 6, &s);
    const realloc = count;
    const initialize = count + 1;
    const first = count + 2;

    try s.writer.writeAll(&.{ 2, 0x01, 1, 0, 0x00 });
    try s.writer.writeUleb128(initialize);
    try s.writer.writeAll(&.{ 0x00, 2, 1, 0, 0x12 });
    try s.writer.writeUleb128(instance + 1);
    try flush(w, 2, &s);

    // Types 1 to 4, then the list and the functions that use them.
    const used = [_][]const u8{ "component-info", "frame-context", "draw-shape", "pixel-frame" };
    try s.writer.writeUleb128(used.len);
    for (used) |name| {
        try s.writer.writeAll(&.{ 0x03, 0x00, 0 });
        try string(&s.writer, name);
    }
    try flush(w, 6, &s);
    try s.writer.writeAll("\x04" ++
        "\x40\x00\x00\x01" ++ // 5: func() -> component-info
        "\x70\x03" ++ // 6: list<draw-shape>
        "\x40\x01\x03ctx\x02\x00\x06" ++ // 7: func(ctx: frame-context) -> list<draw-shape>
        "\x40\x01\x03ctx\x02\x00\x04"); // 8: func(ctx: frame-context) -> pixel-frame
    try flush(w, 7, &s);

    try s.writer.writeUleb128(functions.len);
    for ([functions.len]u8{ 5, 7, 8 }, 0..) |func_type, i| {
        try s.writer.writeAll(&.{ 0x00, 0x00 });
        try s.writer.writeUleb128(first + 2 * i);
        // UTF-8, the memory, realloc, and what to call afterwards.
        try s.writer.writeAll(&.{ 4, 0x00, 0x03, 0, 0x04 });
        try s.writer.writeUleb128(realloc);
        try s.writer.writeByte(0x05);
        try s.writer.writeUleb128(first + 2 * i + 1);
        try s.writer.writeByte(func_type);
    }
    try flush(w, 8, &s);

    try s.writer.writeAll(&.{ 1, 0x01, functions.len });
    for (functions, 0..) |name, i| {
        try s.writer.writeByte(0x00);
        try string(&s.writer, name);
        try s.writer.writeAll(&.{ 0x01, @intCast(i) });
    }
    try flush(w, 5, &s);
    try s.writer.writeAll(&.{ 1, 0x00 });
    try string(&s.writer, interface);
    try s.writer.writeAll(&.{ 0x05, 1, 0x00 });
    try flush(w, 11, &s);
    return out.written();
}

const memory_module = "memory";

/// The parts of Python's core module that matter here.
const Module = struct {
    sections: []const Section,
    imports: []const Import,
    /// As in the file: the types, the imports without their number, and the
    /// limits of the only memory.
    types: []const u8,
    import_bytes: []const u8,
    memory: []const u8,

    const Section = struct { id: u8, body: []const u8 };
    const Import = struct { module: []const u8, name: []const u8, type: u32 };

    fn parse(arena: std.mem.Allocator, bytes: []const u8) !Module {
        if (!std.mem.startsWith(u8, bytes, core_header)) return error.NoCoreModule;
        var sections: std.ArrayList(Section) = .empty;
        var imports: std.ArrayList(Import) = .empty;
        var module: Module = .{ .sections = &.{}, .imports = &.{}, .types = "", .import_bytes = "", .memory = "" };
        var r: Io.Reader = .fixed(bytes[core_header.len..]);
        while (r.bufferedLen() > 0) {
            const id = try r.takeByte();
            const body = try r.take(try r.takeLeb128(u32));
            try sections.append(arena, .{ .id = id, .body = body });
            var section_reader: Io.Reader = .fixed(body);
            switch (id) {
                1 => module.types = body,
                2 => {
                    const count = try section_reader.takeLeb128(u32);
                    module.import_bytes = section_reader.buffered();
                    for (0..count) |_| {
                        const from = try section_reader.take(try section_reader.takeLeb128(u32));
                        const name = try section_reader.take(try section_reader.takeLeb128(u32));
                        if (try section_reader.takeByte() != 0x00) return error.ImportsMoreThanFunctions;
                        try imports.append(arena, .{ .module = from, .name = name, .type = try section_reader.takeLeb128(u32) });
                    }
                },
                5 => {
                    if (try section_reader.takeLeb128(u32) != 1) return error.NotOneMemory;
                    module.memory = section_reader.buffered();
                },
                else => {},
            }
        }
        if (module.memory.len == 0) return error.NotOneMemory;
        module.sections = sections.items;
        module.imports = imports.items;
        return module;
    }

    /// Python with an imported memory, so that the answers can write to it.
    fn withoutMemory(module: Module, arena: std.mem.Allocator) ![]const u8 {
        var out: Allocating = .init(arena);
        try out.writer.writeAll(core_header);
        for (module.sections) |old| switch (old.id) {
            2 => {
                var s: Allocating = .init(arena);
                try s.writer.writeUleb128(module.imports.len + 1);
                try s.writer.writeAll(module.import_bytes);
                try string(&s.writer, memory_module);
                try string(&s.writer, "memory");
                try s.writer.writeByte(0x02);
                try s.writer.writeAll(module.memory);
                try flush(&out.writer, 2, &s);
            },
            5 => {},
            else => try section(&out.writer, old.id, old.body),
        };
        return out.written();
    }

    /// A module with the memory, and a function named "0", "1", and so on for
    /// every import of Python.
    fn answers(module: Module, arena: std.mem.Allocator) ![]const u8 {
        var out: Allocating = .init(arena);
        const w = &out.writer;
        try w.writeAll(core_header);
        try section(w, 1, module.types);
        var s: Allocating = .init(arena);
        try s.writer.writeUleb128(module.imports.len);
        for (module.imports) |import| try s.writer.writeUleb128(import.type);
        try flush(w, 3, &s);
        try s.writer.writeByte(1);
        try s.writer.writeAll(module.memory);
        try flush(w, 5, &s);
        // The time in nanoseconds, and the last random number: (mut i64) 0
        try s.writer.writeAll(&.{ 2, 0x7e, 0x01, 0x42, 0, 0x0b, 0x7e, 0x01, 0x42, 0, 0x0b });
        try flush(w, 6, &s);
        try s.writer.writeUleb128(module.imports.len + 1);
        for (0..module.imports.len) |i| {
            var buffer: [10]u8 = undefined;
            try string(&s.writer, try std.fmt.bufPrint(&buffer, "{d}", .{i}));
            try s.writer.writeByte(0x00);
            try s.writer.writeUleb128(i);
        }
        try string(&s.writer, "memory");
        try s.writer.writeAll(&.{ 0x02, 0 });
        try flush(w, 7, &s);
        try s.writer.writeUleb128(module.imports.len);
        for (module.imports) |import| {
            var body: Allocating = .init(arena);
            try body.writer.writeByte(0); // no locals
            try answer(&body.writer, import);
            try body.writer.writeByte(0x0b);
            try string(&s.writer, body.written());
        }
        try flush(w, 10, &s);
        return out.written();
    }

    /// Writes the instructions for one import. Python only calls the ones
    /// here to start. Anything else stops the visual, and the page says so.
    fn answer(w: *Writer, import: Import) !void {
        const interface, _ = std.mem.cutScalar(u8, import.module, '@') orelse .{ import.module, "" };
        const known = std.meta.stringToEnum(enum {
            @"wasi:cli/environment.get-environment",
            @"wasi:filesystem/preopens.get-directories",
            @"wasi:clocks/monotonic-clock.now",
            @"wasi:clocks/monotonic-clock.get-resolution",
            @"wasi:clocks/system-clock.now",
            @"wasi:clocks/system-clock.get-resolution",
            @"wasi:random/random.get-random-u64",
        }, name: {
            var buffer: [256]u8 = undefined;
            break :name std.fmt.bufPrint(&buffer, "{s}.{s}", .{ interface, import.name }) catch "";
        }) orelse return w.writeByte(0x00); // unreachable
        switch (known) {
            // An empty list: its address and length, both 0.
            .@"wasi:cli/environment.get-environment",
            .@"wasi:filesystem/preopens.get-directories",
            // 1970: seconds, which are 64 bits, then nanoseconds.
            .@"wasi:clocks/system-clock.now",
            => {
                // i64.store (local.get 0) (i64.const 0)
                try w.writeAll(&.{ 0x20, 0, 0x42, 0, 0x37, 2, 0 });
                // i32.store offset=8 (local.get 0) (i32.const 0)
                if (known == .@"wasi:clocks/system-clock.now") try w.writeAll(&.{ 0x20, 0, 0x41, 0, 0x36, 2, 8 });
            },
            // Every look at the clock is one millisecond later.
            .@"wasi:clocks/monotonic-clock.now" => {
                try w.writeAll(&.{ 0x23, 0, 0x42 });
                try w.writeLeb128(@as(i64, std.time.ns_per_ms));
                try w.writeAll(&.{ 0x7c, 0x24, 0, 0x23, 0 });
            },
            .@"wasi:clocks/monotonic-clock.get-resolution",
            .@"wasi:clocks/system-clock.get-resolution",
            => {
                try w.writeByte(0x42);
                try w.writeLeb128(@as(i64, std.time.ns_per_ms));
            },
            // Always the same numbers, from a linear congruential generator.
            .@"wasi:random/random.get-random-u64" => {
                try w.writeAll(&.{ 0x23, 1, 0x42 });
                try w.writeLeb128(@as(i64, 6364136223846793005));
                try w.writeAll(&.{ 0x7e, 0x42 });
                try w.writeLeb128(@as(i64, 1442695040888963407));
                try w.writeAll(&.{ 0x7c, 0x24, 1, 0x23, 1 });
            },
        }
    }
};

fn string(w: *Writer, bytes: []const u8) !void {
    try w.writeUleb128(bytes.len);
    try w.writeAll(bytes);
}

fn section(w: *Writer, id: u8, body: []const u8) !void {
    try w.writeByte(id);
    try string(w, body);
}

/// Writes what is in `s` as a section, and empties it.
fn flush(w: *Writer, id: u8, s: *Allocating) !void {
    try section(w, id, s.written());
    s.clearRetainingCapacity();
}

/// Names a function of a core instance.
fn alias(w: *Writer, instance: usize, name: []const u8) !void {
    try w.writeAll(&.{ 0x00, 0x00, 0x01 });
    try w.writeUleb128(instance);
    try string(w, name);
}