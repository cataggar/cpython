//! `wazig build component`: turn a Python app into a WASI 0.3 component.

const std = @import("std");

const LazyPath = std.Build.LazyPath;
const Step = std.Build.Step;

/// The -D options that describe the app.
pub const AppOptions = struct {
    app: ?[]const u8,
    wit: ?[]const u8,
    world: []const u8,
    paths: []const []const u8,
    includes: []const []const u8,
    extensions: []const []const u8,
    name: ?[]const u8,

    pub fn parse(b: *std.Build) AppOptions {
        return .{
            .app = b.option([]const u8, "app", "component: the Python file to build"),
            .wit = b.option([]const u8, "wit", "component: WIT file or directory. Without it, the app runs as a command"),
            .world = b.option([]const u8, "world", "component: the WIT world that the app implements (default: the only one)") orelse "",
            .paths = b.option([]const []const u8, "python-path", "component: directory to import modules from (repeatable)") orelse &.{},
            .includes = b.option([]const []const u8, "include", "component: module that is imported by name at run time, or package.* (repeatable)") orelse &.{},
            .extensions = b.option([]const []const u8, "ext", "component: C or Zig source of an extension module with the same name (repeatable)") orelse &.{},
            .name = b.option([]const u8, "component-name", "component: name of the .wasm file (default: the name of the app)"),
        };
    }
};

pub const Python = struct {
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    libpython: *Step.Compile,
    pyconfig: *Step.ConfigHeader,
    c_flags: []const []const u8,
    coop_threads: bool,
    wasmtime: []const u8,
    python_exe: *Step.Compile,
    /// Holds bin/pybuilddir.txt for python_exe.
    build_dir: LazyPath,
};

const File = struct {
    directory: LazyPath,
    name: []const u8,

    fn fromOption(path: []const u8) File {
        return .{
            .directory = .{ .cwd_relative = std.fs.path.dirname(path) orelse "." },
            .name = std.fs.path.basename(path),
        };
    }

    fn inCheckout(b: *std.Build, path: []const u8) File {
        return .{ .directory = b.path(std.fs.path.dirname(path).?), .name = std.fs.path.basename(path) };
    }

    fn lazyPath(file: File, b: *std.Build) LazyPath {
        return file.directory.path(b, file.name);
    }

    /// The name of the Python module in the file.
    fn stem(file: File) []const u8 {
        return std.fs.path.stem(file.name);
    }
};

const App = struct {
    name: []const u8,
    source: File,
    wit: ?LazyPath = null,
    world: []const u8 = "",
    paths: []const LazyPath = &.{},
    includes: []const []const u8 = &.{},
    extensions: []const File = &.{},
};

pub fn addSteps(b: *std.Build, options: AppOptions, python: Python) void {
    const component_step = b.step("component", "Build a Python app as a WASI component (needs -Dapp)");
    const bindings_step = b.step("component-bindings", "Write the wit_world Python package for editors and type checkers (needs -Dwit)");
    const test_step = b.step("component-test", "Build and run the component tests and examples");

    if (options.wit) |wit| {
        bindings_step.dependOn(&b.addInstallDirectory(.{
            .source_dir = generateBindings(b, .{ .cwd_relative = wit }, options.world).path(b, "python"),
            .install_dir = .prefix,
            .install_subdir = "bindings",
        }).step);
    } else {
        bindings_step.dependOn(&b.addFail("component-bindings needs -Dwit=<file or directory>").step);
    }

    if (python.target.result.cpu.arch != .wasm32 or python.target.result.os.tag != .wasip3) {
        const fail = b.addFail("components need -Dtarget=wasm32-wasip3");
        component_step.dependOn(&fail.step);
        test_step.dependOn(&fail.step);
        return;
    }
    addTests(b, test_step, python);

    const source: File = .fromOption(options.app orelse {
        component_step.dependOn(&b.addFail("component needs -Dapp=<file.py>").step);
        return;
    });
    if (!std.mem.endsWith(u8, source.name, ".py")) {
        component_step.dependOn(&b.addFail(b.fmt("'{s}' is not a .py file", .{source.name})).step);
        return;
    }
    const paths = b.allocator.alloc(LazyPath, options.paths.len) catch @panic("OOM");
    for (options.paths, paths) |path, *out| out.* = .{ .cwd_relative = path };
    const extensions = b.allocator.alloc(File, options.extensions.len) catch @panic("OOM");
    for (options.extensions, extensions) |path, *out| out.* = .fromOption(path);

    const component = addComponent(b, .{
        .name = options.name orelse source.stem(),
        .source = source,
        .wit = if (options.wit) |wit| .{ .cwd_relative = wit } else null,
        .world = options.world,
        .paths = paths,
        .includes = options.includes,
        .extensions = extensions,
    }, python);
    component_step.dependOn(&b.addInstallArtifact(component, .{}).step);
}

fn addComponent(b: *std.Build, app: App, python: Python) *Step.Compile {
    const root = b.createModule(.{
        .target = python.target,
        .optimize = python.optimize,
        .link_libc = true,
        .single_threaded = !python.coop_threads,
        .strip = python.optimize != .debug,
    });
    root.addConfigHeader(python.pyconfig);
    root.addIncludePath(b.path("Include"));
    root.linkLibrary(python.libpython);

    var flags: std.ArrayList([]const u8) = .empty;
    flags.appendSlice(b.allocator, python.c_flags) catch @panic("OOM");
    const bindings = if (app.wit) |wit| generateBindings(b, wit, app.world) else null;
    if (bindings) |dir| {
        const abi = b.createModule(.{ .root_source_file = b.path("Platforms/WASI/component/abi.zig") });
        const runtime = b.createModule(.{
            .root_source_file = b.path("Platforms/WASI/component/runtime.zig"),
            .imports = &.{.{ .name = "abi", .module = abi }},
        });
        root.root_source_file = dir.path(b, "glue.zig");
        root.addImport("abi", abi);
        root.addImport("runtime", runtime);
        flags.append(b.allocator, b.fmt("-DCOMPONENT_APP=\"{s}\"", .{app.source.stem()})) catch @panic("OOM");
    } else {
        flags.append(b.allocator, "-DCOMPONENT_COMMAND") catch @panic("OOM");
    }
    root.addCSourceFile(.{ .file = b.path("Platforms/WASI/component/init.c"), .flags = flags.items });
    root.addCSourceFile(.{ .file = freezeApp(b, app, bindings, python), .flags = python.c_flags });
    addExtensions(b, root, app.extensions, python);

    const component = b.addExecutable(.{
        .name = app.name,
        .root_module = root,
        // LLD cannot link wazig's cooperative threads.
        .use_llvm = if (python.coop_threads) false else null,
        .use_lld = if (python.coop_threads) false else null,
    });
    component.stack_size = 16 * 1024 * 1024;
    if (app.wit) |wit| {
        component.wasi_exec_model = .reactor;
        component.wit_path = wit;
        if (app.world.len != 0) component.wit_world = app.world;
    }
    return component;
}

/// Returns a directory with glue.zig and python/wit_world/.
fn generateBindings(b: *std.Build, wit: LazyPath, world: []const u8) LazyPath {
    const run = addBindgen(b, wit, world) orelse return b.path(".");
    return run.addOutputDirectoryArg("component");
}

fn addBindgen(b: *std.Build, wit: LazyPath, world: []const u8) ?*Step.Run {
    const dependency = b.lazyDependency("wabt", .{}) orelse return null;
    const wabt = b.createModule(.{ .root_source_file = dependency.path("src/root.zig") });
    const wabt_options = b.addOptions();
    wabt_options.addOption([]const u8, "version", "cpython");
    wabt.addOptions("build_options", wabt_options);
    const bindgen = b.addExecutable(.{
        .name = "bindgen",
        .root_module = b.createModule(.{
            .root_source_file = b.path("Platforms/WASI/component/bindgen.zig"),
            .target = b.graph.host,
            .imports = &.{
                .{ .name = "abi", .module = b.createModule(.{ .root_source_file = b.path("Platforms/WASI/component/abi.zig") }) },
                .{ .name = "wabt", .module = wabt },
            },
        }),
    });
    const run = b.addRunArtifact(bindgen);
    // The build system does not look for changes inside directories.
    run.has_side_effects = true;
    run.addDirectoryArg(wit);
    run.addArg(world);
    return run;
}

/// Returns a C file with the app and every module it can import.
fn freezeApp(b: *std.Build, app: App, bindings: ?LazyPath, python: Python) LazyPath {
    const run = b.addSystemCommand(&.{ python.wasmtime, "run", "--config" });
    run.setName(b.fmt("freeze {s}", .{app.name}));
    run.has_side_effects = true;
    run.setCwd(b.path("."));
    run.addFileArg(b.path("Platforms/WASI/wasmtime.toml"));
    run.addArgs(&.{ "--dir", ".::/" });
    run.addDirectoryArg2(python.build_dir, .{ .prefix = "--dir=", .suffix = "::/zig-out" });
    run.addDirectoryArg2(app.source.directory, .{ .prefix = "--dir=", .suffix = "::/app" });
    for (app.paths, 0..) |path, i| {
        run.addDirectoryArg2(path, .{ .prefix = "--dir=", .suffix = b.fmt("::/path{d}", .{i}) });
    }
    if (bindings) |dir| {
        run.addDirectoryArg2(dir.path(b, "python"), .{ .prefix = "--dir=", .suffix = "::/bindings" });
    }
    const out = run.addOutputDirectoryArg2("frozen", .{ .prefix = "--dir=", .suffix = "::/out" });
    run.addArgs(&.{ "--argv0", "/zig-out/bin/python.wasm" });
    run.addArtifactArg(python.python_exe);

    run.addArgs(&.{ "-X", "frozen_modules=off", "/Platforms/WASI/component/freeze.py", "--out", "/out" });
    for (0..app.paths.len) |i| run.addArgs(&.{ "--path", b.fmt("/path{d}", .{i}) });
    run.addArgs(if (bindings == null) &.{"--main"} else &.{ "--path", "/bindings" });
    for (app.includes) |name| run.addArgs(&.{ "--include", name });
    for (app.extensions) |extension| run.addArgs(&.{ "--extension", extension.stem() });
    run.addArg(b.fmt("/app/{s}", .{app.source.name}));
    return out.path(b, "frozen_app.c");
}

/// Compile extension modules, and add them to the built-in modules.
fn addExtensions(b: *std.Build, root: *std.Build.Module, extensions: []const File, python: Python) void {
    var table: std.Io.Writer.Allocating = .init(b.allocator);
    writeInittab(&table.writer, extensions) catch @panic("OOM");
    const files = b.addWriteFiles();
    root.addCSourceFile(.{ .file = files.add("extensions.c", table.written()), .flags = python.c_flags });

    for (extensions) |extension| {
        if (!std.mem.endsWith(u8, extension.name, ".zig")) {
            root.addCSourceFile(.{ .file = extension.lazyPath(b), .flags = python.c_flags });
            continue;
        }
        root.addObject(b.addObject(.{
            .name = extension.stem(),
            .root_module = b.createModule(.{
                .root_source_file = extension.lazyPath(b),
                .target = python.target,
                .optimize = python.optimize,
                .link_libc = true,
                .single_threaded = !python.coop_threads,
            }),
        }));
    }
}

fn writeInittab(w: *std.Io.Writer, extensions: []const File) std.Io.Writer.Error!void {
    try w.writeAll("#include \"Python.h\"\n\n");
    for (extensions) |extension| {
        try w.print("extern PyObject *PyInit_{s}(void);\n", .{extension.stem()});
    }
    try w.writeAll("\nstruct _inittab component_extensions[] = {\n");
    for (extensions) |extension| {
        try w.print("    {{\"{s}\", PyInit_{s}}},\n", .{ extension.stem(), extension.stem() });
    }
    try w.writeAll("    {0},\n};\n");
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

fn addTests(b: *std.Build, step: *Step, python: Python) void {
    const wabt = b.lazyDependency("wabt", .{ .target = b.graph.host, .optimize = .safe }) orelse return;
    const tests = "Platforms/WASI/component/tests";
    const examples = "Platforms/WASI/component/examples";

    const abi_test = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("Platforms/WASI/component/abi.zig"),
        .target = b.graph.host,
    }) });
    step.dependOn(&b.addRunArtifact(abi_test).step);

    // The example from the Component Model tutorial.
    const adder = addComponent(b, .{
        .name = "adder",
        .source = .inCheckout(b, examples ++ "/adder/app.py"),
        .wit = b.path(examples ++ "/adder/wit"),
    }, python);
    expectCall(b, step, python, adder.getEmittedBin(), "add(1, 2)", "3\n");

    const native = addComponent(b, .{
        .name = "native",
        .source = .inCheckout(b, examples ++ "/native/app.py"),
        .extensions = &.{
            .inCheckout(b, examples ++ "/native/fastmath.c"),
            .inCheckout(b, examples ++ "/native/checksum.zig"),
        },
    }, python);
    const run_native = addWasmtime(b, python, &.{});
    run_native.addArtifactArg(native);
    run_native.addArgs(&.{ "48", "36" });
    run_native.expectStdOutEqual("gcd(48, 36) = 12\ncrc32 = 0x3610a686\n");
    step.dependOn(&run_native.step);

    const command = addComponent(b, .{
        .name = "command",
        .source = .inCheckout(b, tests ++ "/command.py"),
        .paths = &.{b.path(tests ++ "/lib")},
    }, python);
    const run_command = addWasmtime(b, python, &.{ "--env", "NAME=value" });
    _ = run_command.addOutputDirectoryArg2("data", .{ .prefix = "--dir=", .suffix = "::/data" });
    run_command.addArtifactArg(command);
    run_command.addArg("argument");
    run_command.setStdIn(.{ .bytes = "input\n" });
    run_command.expectStdOutEqual("written input ['argument'] value\n");
    run_command.expectStdErrEqual("to stderr\n");
    run_command.expectExitCode(7);
    step.dependOn(&run_command.step);

    // caller.py calls every function in provider.py.
    const wit = b.path(tests ++ "/wit");
    const provider = addComponent(b, .{
        .name = "provider",
        .source = .inCheckout(b, tests ++ "/provider.py"),
        .wit = wit,
        .world = "provider",
    }, python);
    const caller = addComponent(b, .{
        .name = "caller",
        .source = .inCheckout(b, tests ++ "/caller.py"),
        .wit = wit,
        .world = "caller",
    }, python);
    const compose = b.addRunArtifact(wabtProgram(wabt));
    compose.addArgs(&.{ "component", "compose", "-d" });
    compose.addArtifactArg(provider);
    compose.addArg("-o");
    const composed = compose.addOutputFileArg("composed.wasm");
    compose.addArtifactArg(caller);
    expectCall(b, step, python, composed, "run()", "ok(\"passed\")\n");
    expectCall(b, step, python, composed, "mix(red)", "green\n");

    const provided = provider.getEmittedBin();
    expectCall(b, step, python, provided, "double(21)", "42\n");
    expectCall(b, step, python, provided, "to-meters({value: 10, unit: foot})", "{value: 3.048, unit: meter}\n");
    expectCall(b, step, python, provided, "parse(\"foot\")", "some(foot)\n");

    const crash = addWasmtime(b, python, &.{ "--env", "NO_COLOR=1", "--invoke", "crash()" });
    // The traceback must not wait for the source files.
    crash.addDirectoryArg2(b.path(tests), .{ .prefix = "--dir=", .suffix = "::/" });
    crash.addFileArg(provided);
    crash.expectStdOutEqual("about to crash\n");
    crash.addCheck(.{ .expect_stderr_match = "RuntimeError: on purpose" });
    crash.addCheck(.{ .expect_stderr_match = "crash() failed" });
    crash.expectExitCode(134);
    step.dependOn(&crash.step);

    expectBindgenError(b, step, b.path(tests ++ "/unsupported.wit"), "text", "Move it into an interface");
    expectBindgenError(b, step, b.path(tests ++ "/unsupported.wit"), "handles", "'file' in test:unsupported/files@0.1.0 uses a resource, which is not supported yet");
}

fn addWasmtime(b: *std.Build, python: Python, args: []const []const u8) *Step.Run {
    const run = b.addSystemCommand(&.{ python.wasmtime, "run", "--config" });
    run.addFileArg(b.path("Platforms/WASI/wasmtime.toml"));
    run.addArgs(args);
    return run;
}

fn expectCall(b: *std.Build, step: *Step, python: Python, component: LazyPath, call: []const u8, expected: []const u8) void {
    const run = addWasmtime(b, python, &.{ "--invoke", call });
    run.setName(b.fmt("call {s}", .{call}));
    run.addDirectoryArg2(b.path("Platforms/WASI/component/tests"), .{ .prefix = "--dir=", .suffix = "::/" });
    run.addFileArg(component);
    run.expectStdOutEqual(expected);
    step.dependOn(&run.step);
}

fn expectBindgenError(b: *std.Build, step: *Step, wit: LazyPath, world: []const u8, message: []const u8) void {
    const run = addBindgen(b, wit, world) orelse return;
    _ = run.addOutputDirectoryArg("component");
    run.addCheck(.{ .expect_stderr_match = message });
    run.expectExitCode(1);
    step.dependOn(&run.step);
}

fn wabtProgram(wabt: *std.Build.Dependency) *Step.Compile {
    for (wabt.builder.getInstallStep().dependencies.items) |dependency| {
        const install = dependency.cast(Step.InstallArtifact) orelse continue;
        if (install.artifact.kind == .exe) return install.artifact;
    }
    @panic("the wabt package has no program");
}
