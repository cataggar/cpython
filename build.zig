const std = @import("std");
const component = @import("Platforms/WASI/component/build_component.zig");

comptime {
    if (!@hasField(std.Target.Os.Tag, "wasip3")) {
        @compileError("build.zig needs the native wazig compiler (https://github.com/wazig-dev/wazig), run as `wazig build`. Upstream Zig has no wasip3 target.");
    }
}

const py_major = 3;
const py_minor = 16;
const py_micro = 0;
const py_release_level = "alpha";
const py_release_serial = 3;
const py_version = "3.16";
const py_version_nodot = "316";
const py_version_full = "3.16.0a3+dev";
const py_hexversion: u32 = 0x031000A3;

const FrozenSpec = struct {
    name: []const u8,
    src: []const u8,
    header: []const u8,
};

const StaticModuleSpec = struct {
    /// Registration name in _PyImport_Inittab (e.g. "math.integer").
    reg_name: []const u8,
    /// C PyInit_<sym> suffix (e.g. "math_integer").
    init_sym: []const u8,
    sources: []const []const u8,
    is_hacl: bool = false,
    is_limited_api: bool = false,
};

const frozen_modules = [_]FrozenSpec{
    .{ .name = "importlib._bootstrap", .src = "Lib/importlib/_bootstrap.py", .header = "importlib._bootstrap.h" },
    .{ .name = "importlib._bootstrap_external", .src = "Lib/importlib/_bootstrap_external.py", .header = "importlib._bootstrap_external.h" },
    .{ .name = "zipimport", .src = "Lib/zipimport.py", .header = "zipimport.h" },
    .{ .name = "builtins", .src = "Lib/_pybuiltins.py", .header = "builtins.h" },
    .{ .name = "abc", .src = "Lib/abc.py", .header = "abc.h" },
    .{ .name = "codecs", .src = "Lib/codecs.py", .header = "codecs.h" },
    .{ .name = "io", .src = "Lib/io.py", .header = "io.h" },
    .{ .name = "_collections_abc", .src = "Lib/_collections_abc.py", .header = "_collections_abc.h" },
    .{ .name = "_sitebuiltins", .src = "Lib/_sitebuiltins.py", .header = "_sitebuiltins.h" },
    .{ .name = "genericpath", .src = "Lib/genericpath.py", .header = "genericpath.h" },
    .{ .name = "ntpath", .src = "Lib/ntpath.py", .header = "ntpath.h" },
    .{ .name = "posixpath", .src = "Lib/posixpath.py", .header = "posixpath.h" },
    .{ .name = "os", .src = "Lib/os.py", .header = "os.h" },
    .{ .name = "site", .src = "Lib/site.py", .header = "site.h" },
    .{ .name = "stat", .src = "Lib/stat.py", .header = "stat.h" },
    .{ .name = "linecache", .src = "Lib/linecache.py", .header = "linecache.h" },
    .{ .name = "importlib.util", .src = "Lib/importlib/util.py", .header = "importlib.util.h" },
    .{ .name = "importlib.machinery", .src = "Lib/importlib/machinery.py", .header = "importlib.machinery.h" },
    .{ .name = "runpy", .src = "Lib/runpy.py", .header = "runpy.h" },
    .{ .name = "__hello__", .src = "Lib/__hello__.py", .header = "__hello__.h" },
    .{ .name = "__phello__", .src = "Lib/__phello__/__init__.py", .header = "__phello__.h" },
    .{ .name = "__phello__.ham", .src = "Lib/__phello__/ham/__init__.py", .header = "__phello__.ham.h" },
    .{ .name = "__phello__.ham.eggs", .src = "Lib/__phello__/ham/eggs.py", .header = "__phello__.ham.eggs.h" },
    .{ .name = "__phello__.spam", .src = "Lib/__phello__/spam.py", .header = "__phello__.spam.h" },
    .{ .name = "frozen_only", .src = "Tools/freeze/flag.py", .header = "frozen_only.h" },
    .{ .name = "getpath", .src = "Modules/getpath.py", .header = "getpath.h" },
};

const parser_sources = [_][]const u8{
    "Parser/token.c",
    "Parser/pegen.c",
    "Parser/pegen_errors.c",
    "Parser/action_helpers.c",
    "Parser/parser.c",
    "Parser/parser_invalid.c",
    "Parser/string_parser.c",
    "Parser/peg_api.c",
    "Parser/lexer/lexer.c",
    "Parser/lexer/layout.c",
    "Parser/lexer/number.c",
    "Parser/lexer/state.c",
    "Parser/lexer/string.c",
    "Parser/tokenizer/decoder.c",
    "Parser/tokenizer/api.c",
    "Parser/tokenizer/reader.c",
    "Parser/tokenizer/source.c",
    "Parser/tokenizer/helpers.c",
    "Parser/myreadline.c",
};

const object_sources = [_][]const u8{
    "Objects/abstract.c",
    "Objects/boolobject.c",
    "Objects/bytes_methods.c",
    "Objects/bytearrayobject.c",
    "Objects/bytesobject.c",
    "Objects/call.c",
    "Objects/capsule.c",
    "Objects/cellobject.c",
    "Objects/classobject.c",
    "Objects/codeobject.c",
    "Objects/complexobject.c",
    "Objects/descrobject.c",
    "Objects/enumobject.c",
    "Objects/exceptions.c",
    "Objects/genericaliasobject.c",
    "Objects/genobject.c",
    "Objects/fileobject.c",
    "Objects/floatobject.c",
    "Objects/frameobject.c",
    "Objects/funcobject.c",
    "Objects/interpolationobject.c",
    "Objects/iterobject.c",
    "Objects/lazyimportobject.c",
    "Objects/listobject.c",
    "Objects/longobject.c",
    "Objects/dictobject.c",
    "Objects/odictobject.c",
    "Objects/memoryobject.c",
    "Objects/methodobject.c",
    "Objects/moduleobject.c",
    "Objects/namespaceobject.c",
    "Objects/object.c",
    "Objects/obmalloc.c",
    "Objects/picklebufobject.c",
    "Objects/rangeobject.c",
    "Objects/sentinelobject.c",
    "Objects/setobject.c",
    "Objects/sliceobject.c",
    "Objects/structseq.c",
    "Objects/templateobject.c",
    "Objects/tupleobject.c",
    "Objects/typeobject.c",
    "Objects/typevarobject.c",
    "Objects/unicode_format.c",
    "Objects/unicode_formatter.c",
    "Objects/unicode_writer.c",
    "Objects/unicodectype.c",
    "Objects/unicodeobject.c",
    "Objects/unionobject.c",
    "Objects/weakrefobject.c",
};

const python_core_sources = [_][]const u8{
    "Python/_contextvars.c",
    "Python/_strptime.c",
    "Python/_warnings.c",
    "Python/Python-ast.c",
    "Python/Python-tokenize.c",
    "Python/asdl.c",
    "Python/assemble.c",
    "Python/ast.c",
    "Python/ast_preprocess.c",
    "Python/ast_unparse.c",
    "Python/bltinmodule.c",
    "Python/brc.c",
    "Python/ceval.c",
    "Python/codecs.c",
    "Python/codegen.c",
    "Python/compile.c",
    "Python/context.c",
    "Python/critical_section.c",
    "Python/crossinterp.c",
    "Python/dynamic_annotations.c",
    "Python/errors.c",
    "Python/flowgraph.c",
    "Python/frame.c",
    "Python/frozenmain.c",
    "Python/future.c",
    "Python/gc.c",
    "Python/gc_free_threading.c",
    "Python/gc_gil.c",
    "Python/getargs.c",
    "Python/getcompiler.c",
    "Python/getcopyright.c",
    "Python/getversion.c",
    "Python/ceval_gil.c",
    "Python/hamt.c",
    "Python/hashtable.c",
    "Python/import.c",
    "Python/importdl.c",
    "Python/index_pool.c",
    "Python/initconfig.c",
    "Python/interpconfig.c",
    "Python/instrumentation.c",
    "Python/instruction_sequence.c",
    "Python/intrinsics.c",
    "Python/jit.c",
    "Python/jit_publish.c",
    "Python/legacy_tracing.c",
    "Python/lock.c",
    "Python/marshal.c",
    "Python/modsupport.c",
    "Python/mysnprintf.c",
    "Python/mystrtoul.c",
    "Python/object_stack.c",
    "Python/optimizer.c",
    "Python/parking_lot.c",
    "Python/pathconfig.c",
    "Python/preconfig.c",
    "Python/pyarena.c",
    "Python/pyctype.c",
    "Python/pyfpe.c",
    "Python/pyhash.c",
    "Python/pylifecycle.c",
    "Python/pymath.c",
    "Python/pystate.c",
    "Python/pystats.c",
    "Python/pythonrun.c",
    "Python/pytime.c",
    "Python/qsbr.c",
    "Python/bootstrap_hash.c",
    "Python/specialize.c",
    "Python/slots.c",
    "Python/slots_generated.c",
    "Python/stackrefs.c",
    "Python/structmember.c",
    "Python/symtable.c",
    "Python/thread.c",
    "Python/traceback.c",
    "Python/tracemalloc.c",
    "Python/typecache.c",
    "Python/uniqueid.c",
    "Python/getopt.c",
    "Python/pystrcmp.c",
    "Python/pystrtod.c",
    "Python/pystrhex.c",
    "Python/dtoa.c",
    "Python/fileutils.c",
    "Python/suggestions.c",
    "Python/perf_trampoline.c",
    "Python/perf_jit_trampoline.c",
    "Python/jit_unwind.c",
    "Python/remote_debugging.c",
    "Python/dynload_stub.c",
    "Modules/main.c",
    "Modules/gcmodule.c",
};

const bootstrap_modules = [_]StaticModuleSpec{
    .{ .reg_name = "atexit", .init_sym = "atexit", .sources = &.{"Modules/atexitmodule.c"} },
    .{ .reg_name = "faulthandler", .init_sym = "faulthandler", .sources = &.{"Modules/faulthandler.c"} },
    .{ .reg_name = "posix", .init_sym = "posix", .sources = &.{"Modules/posixmodule.c"} },
    .{ .reg_name = "_signal", .init_sym = "_signal", .sources = &.{"Modules/signalmodule.c"} },
    .{ .reg_name = "_tracemalloc", .init_sym = "_tracemalloc", .sources = &.{"Modules/_tracemalloc.c"} },
    .{ .reg_name = "_suggestions", .init_sym = "_suggestions", .sources = &.{"Modules/_suggestions.c"} },
    .{ .reg_name = "_datetime", .init_sym = "_datetime", .sources = &.{"Modules/_datetimemodule.c"} },
    .{ .reg_name = "_codecs", .init_sym = "_codecs", .sources = &.{"Modules/_codecsmodule.c"} },
    .{ .reg_name = "_collections", .init_sym = "_collections", .sources = &.{"Modules/_collectionsmodule.c"} },
    .{ .reg_name = "errno", .init_sym = "errno", .sources = &.{"Modules/errnomodule.c"} },
    .{
        .reg_name = "_io",
        .init_sym = "_io",
        .sources = &.{
            "Modules/_io/_iomodule.c",
            "Modules/_io/iobase.c",
            "Modules/_io/fileio.c",
            "Modules/_io/bytesio.c",
            "Modules/_io/bufferedio.c",
            "Modules/_io/textio.c",
            "Modules/_io/stringio.c",
        },
    },
    .{ .reg_name = "itertools", .init_sym = "itertools", .sources = &.{"Modules/itertoolsmodule.c"} },
    .{ .reg_name = "_sre", .init_sym = "_sre", .sources = &.{"Modules/_sre/sre.c"} },
    .{ .reg_name = "_sysconfig", .init_sym = "_sysconfig", .sources = &.{"Modules/_sysconfig.c"} },
    .{ .reg_name = "_thread", .init_sym = "_thread", .sources = &.{"Modules/_threadmodule.c"} },
    .{ .reg_name = "time", .init_sym = "time", .sources = &.{"Modules/timemodule.c"} },
    .{ .reg_name = "_types", .init_sym = "_types", .sources = &.{"Modules/_typesmodule.c"} },
    .{ .reg_name = "_typing", .init_sym = "_typing", .sources = &.{"Modules/_typingmodule.c"} },
    .{ .reg_name = "_weakref", .init_sym = "_weakref", .sources = &.{"Modules/_weakref.c"} },
    .{ .reg_name = "_abc", .init_sym = "_abc", .sources = &.{"Modules/_abc.c"} },
    .{ .reg_name = "_functools", .init_sym = "_functools", .sources = &.{"Modules/_functoolsmodule.c"} },
    .{ .reg_name = "_locale", .init_sym = "_locale", .sources = &.{"Modules/_localemodule.c"} },
    .{ .reg_name = "_opcode", .init_sym = "_opcode", .sources = &.{"Modules/_opcode.c"} },
    .{ .reg_name = "_operator", .init_sym = "_operator", .sources = &.{"Modules/_operator.c"} },
    .{ .reg_name = "_stat", .init_sym = "_stat", .sources = &.{"Modules/_stat.c"} },
    .{ .reg_name = "_symtable", .init_sym = "_symtable", .sources = &.{"Modules/symtablemodule.c"} },
};

const wasi_stdlib_modules = [_]StaticModuleSpec{
    .{ .reg_name = "array", .init_sym = "array", .sources = &.{"Modules/arraymodule.c"} },
    .{ .reg_name = "_bisect", .init_sym = "_bisect", .sources = &.{"Modules/_bisectmodule.c"} },
    .{ .reg_name = "_csv", .init_sym = "_csv", .sources = &.{"Modules/_csv.c"} },
    .{ .reg_name = "_heapq", .init_sym = "_heapq", .sources = &.{"Modules/_heapqmodule.c"} },
    .{ .reg_name = "_json", .init_sym = "_json", .sources = &.{"Modules/_json.c"} },
    .{ .reg_name = "_lsprof", .init_sym = "_lsprof", .sources = &.{ "Modules/_lsprof.c", "Modules/rotatingtree.c" } },
    .{ .reg_name = "math.integer", .init_sym = "math_integer", .sources = &.{"Modules/mathintegermodule.c"} },
    .{ .reg_name = "_pickle", .init_sym = "_pickle", .sources = &.{"Modules/_pickle.c"} },
    .{ .reg_name = "_queue", .init_sym = "_queue", .sources = &.{"Modules/_queuemodule.c"} },
    .{ .reg_name = "_random", .init_sym = "_random", .sources = &.{"Modules/_randommodule.c"} },
    .{ .reg_name = "_struct", .init_sym = "_struct", .sources = &.{"Modules/_struct.c"} },
    .{ .reg_name = "_zoneinfo", .init_sym = "_zoneinfo", .sources = &.{"Modules/_zoneinfo.c"} },
    .{ .reg_name = "math", .init_sym = "math", .sources = &.{"Modules/mathmodule.c"} },
    .{ .reg_name = "cmath", .init_sym = "cmath", .sources = &.{"Modules/cmathmodule.c"} },
    .{ .reg_name = "_statistics", .init_sym = "_statistics", .sources = &.{"Modules/_statisticsmodule.c"} },
    .{ .reg_name = "binascii", .init_sym = "binascii", .sources = &.{"Modules/binascii.c"} },
    .{ .reg_name = "_md5", .init_sym = "_md5", .sources = &.{"Modules/md5module.c"}, .is_hacl = true },
    .{ .reg_name = "_sha1", .init_sym = "_sha1", .sources = &.{"Modules/sha1module.c"}, .is_hacl = true },
    .{ .reg_name = "_sha2", .init_sym = "_sha2", .sources = &.{"Modules/sha2module.c"}, .is_hacl = true },
    .{ .reg_name = "_sha3", .init_sym = "_sha3", .sources = &.{"Modules/sha3module.c"}, .is_hacl = true },
    .{ .reg_name = "_blake2", .init_sym = "_blake2", .sources = &.{"Modules/blake2module.c"}, .is_hacl = true },
    .{ .reg_name = "_hmac", .init_sym = "_hmac", .sources = &.{"Modules/hmacmodule.c"}, .is_hacl = true },
    .{ .reg_name = "pyexpat", .init_sym = "pyexpat", .sources = &.{"Modules/pyexpat.c"} },
    .{ .reg_name = "_elementtree", .init_sym = "_elementtree", .sources = &.{"Modules/_elementtree.c"} },
    .{ .reg_name = "_codecs_cn", .init_sym = "_codecs_cn", .sources = &.{"Modules/cjkcodecs/_codecs_cn.c"} },
    .{ .reg_name = "_codecs_hk", .init_sym = "_codecs_hk", .sources = &.{"Modules/cjkcodecs/_codecs_hk.c"} },
    .{ .reg_name = "_codecs_iso2022", .init_sym = "_codecs_iso2022", .sources = &.{"Modules/cjkcodecs/_codecs_iso2022.c"} },
    .{ .reg_name = "_codecs_jp", .init_sym = "_codecs_jp", .sources = &.{"Modules/cjkcodecs/_codecs_jp.c"} },
    .{ .reg_name = "_codecs_kr", .init_sym = "_codecs_kr", .sources = &.{"Modules/cjkcodecs/_codecs_kr.c"} },
    .{ .reg_name = "_codecs_tw", .init_sym = "_codecs_tw", .sources = &.{"Modules/cjkcodecs/_codecs_tw.c"} },
    .{ .reg_name = "_multibytecodec", .init_sym = "_multibytecodec", .sources = &.{"Modules/cjkcodecs/multibytecodec.c"} },
    .{ .reg_name = "unicodedata", .init_sym = "unicodedata", .sources = &.{"Modules/unicodedata.c"} },
    .{ .reg_name = "select", .init_sym = "select", .sources = &.{"Modules/selectmodule.c"} },
    .{ .reg_name = "_socket", .init_sym = "_socket", .sources = &.{"Modules/socketmodule.c"} },
    .{ .reg_name = "_asyncio", .init_sym = "_asyncio", .sources = &.{"Modules/_asynciomodule.c"} },
};

const wasi_test_modules = [_]StaticModuleSpec{
    .{ .reg_name = "xxsubtype", .init_sym = "xxsubtype", .sources = &.{"Modules/xxsubtype.c"} },
    .{
        .reg_name = "_xxtestfuzz",
        .init_sym = "_xxtestfuzz",
        .sources = &.{ "Modules/_xxtestfuzz/_xxtestfuzz.c", "Modules/_xxtestfuzz/fuzzer.c" },
    },
    .{ .reg_name = "_testbuffer", .init_sym = "_testbuffer", .sources = &.{"Modules/_testbuffer.c"} },
    .{
        .reg_name = "_testinternalcapi",
        .init_sym = "_testinternalcapi",
        .sources = &.{
            "Modules/_testinternalcapi.c",
            "Modules/_testinternalcapi/test_lock.c",
            "Modules/_testinternalcapi/pytime.c",
            "Modules/_testinternalcapi/set.c",
            "Modules/_testinternalcapi/test_critical_sections.c",
            "Modules/_testinternalcapi/complex.c",
            "Modules/_testinternalcapi/interpreter.c",
            "Modules/_testinternalcapi/tokenizer.c",
            "Modules/_testinternalcapi/tuple.c",
            "Modules/_testinternalcapi/typecache.c",
        },
    },
    .{
        .reg_name = "_testcapi",
        .init_sym = "_testcapi",
        .sources = &.{
            "Modules/_testcapimodule.c",
            "Modules/_testcapi/vectorcall.c",
            "Modules/_testcapi/heaptype.c",
            "Modules/_testcapi/abstract.c",
            "Modules/_testcapi/unicode.c",
            "Modules/_testcapi/dict.c",
            "Modules/_testcapi/set.c",
            "Modules/_testcapi/list.c",
            "Modules/_testcapi/tuple.c",
            "Modules/_testcapi/getargs.c",
            "Modules/_testcapi/datetime.c",
            "Modules/_testcapi/docstring.c",
            "Modules/_testcapi/mem.c",
            "Modules/_testcapi/watchers.c",
            "Modules/_testcapi/long.c",
            "Modules/_testcapi/float.c",
            "Modules/_testcapi/complex.c",
            "Modules/_testcapi/numbers.c",
            "Modules/_testcapi/structmember.c",
            "Modules/_testcapi/exceptions.c",
            "Modules/_testcapi/code.c",
            "Modules/_testcapi/buffer.c",
            "Modules/_testcapi/pyatomic.c",
            "Modules/_testcapi/run.c",
            "Modules/_testcapi/file.c",
            "Modules/_testcapi/codec.c",
            "Modules/_testcapi/immortal.c",
            "Modules/_testcapi/gc.c",
            "Modules/_testcapi/hash.c",
            "Modules/_testcapi/time.c",
            "Modules/_testcapi/bytes.c",
            "Modules/_testcapi/object.c",
            "Modules/_testcapi/modsupport.c",
            "Modules/_testcapi/monitoring.c",
            "Modules/_testcapi/config.c",
            "Modules/_testcapi/import.c",
            "Modules/_testcapi/frame.c",
            "Modules/_testcapi/type.c",
            "Modules/_testcapi/function.c",
            "Modules/_testcapi/module.c",
            "Modules/_testcapi/weakref.c",
            "Modules/_testcapi/marshal.c",
            "Modules/_testcapi/fpcast.c",
        },
    },
    .{
        .reg_name = "_testlimitedcapi",
        .init_sym = "_testlimitedcapi",
        .sources = &.{
            "Modules/_testlimitedcapi.c",
            "Modules/_testlimitedcapi/abstract.c",
            "Modules/_testlimitedcapi/buffer.c",
            "Modules/_testlimitedcapi/bytearray.c",
            "Modules/_testlimitedcapi/bytes.c",
            "Modules/_testlimitedcapi/capsule.c",
            "Modules/_testlimitedcapi/codec.c",
            "Modules/_testlimitedcapi/complex.c",
            "Modules/_testlimitedcapi/dict.c",
            "Modules/_testlimitedcapi/eval.c",
            "Modules/_testlimitedcapi/float.c",
            "Modules/_testlimitedcapi/heaptype_relative.c",
            "Modules/_testlimitedcapi/import.c",
            "Modules/_testlimitedcapi/list.c",
            "Modules/_testlimitedcapi/long.c",
            "Modules/_testlimitedcapi/object.c",
            "Modules/_testlimitedcapi/pyos.c",
            "Modules/_testlimitedcapi/set.c",
            "Modules/_testlimitedcapi/slice.c",
            "Modules/_testlimitedcapi/slots.c",
            "Modules/_testlimitedcapi/sys.c",
            "Modules/_testlimitedcapi/threadstate.c",
            "Modules/_testlimitedcapi/tuple.c",
            "Modules/_testlimitedcapi/unicode.c",
            "Modules/_testlimitedcapi/vectorcall_limited.c",
            "Modules/_testlimitedcapi/version.c",
            "Modules/_testlimitedcapi/file.c",
            "Modules/_testlimitedcapi/weakref.c",
            "Modules/_testlimitedcapi/run.c",
            "Modules/_testlimitedcapi/type.c",
            "Modules/_testlimitedcapi/hash.c",
            "Modules/_testlimitedcapi/build.c",
        },
        .is_limited_api = true,
    },
    .{ .reg_name = "_testclinic", .init_sym = "_testclinic", .sources = &.{"Modules/_testclinic.c"} },
    .{
        .reg_name = "_testclinic_limited",
        .init_sym = "_testclinic_limited",
        .sources = &.{"Modules/_testclinic_limited.c"},
        .is_limited_api = true,
    },
};

const expat_sources = [_][]const u8{
    "Modules/expat/xcs.c",
    "Modules/expat/xmlparse.c",
    "Modules/expat/xmlrole.c",
    "Modules/expat/xmltok.c",
};

const hacl_sources = [_][]const u8{
    "Modules/_hacl/Hacl_Hash_MD5.c",
    "Modules/_hacl/Hacl_Hash_SHA1.c",
    "Modules/_hacl/Hacl_Hash_SHA2.c",
    "Modules/_hacl/Hacl_Hash_SHA3.c",
    "Modules/_hacl/Hacl_Hash_Blake2s.c",
    "Modules/_hacl/Hacl_Hash_Blake2b.c",
    "Modules/_hacl/Lib_Memzero0.c",
    "Modules/_hacl/Hacl_HMAC.c",
    "Modules/_hacl/Hacl_Streaming_HMAC.c",
};

const sqlite3_sources = [_][]const u8{
    "Modules/_sqlite/blob.c",
    "Modules/_sqlite/connection.c",
    "Modules/_sqlite/cursor.c",
    "Modules/_sqlite/microprotocols.c",
    "Modules/_sqlite/module.c",
    "Modules/_sqlite/prepare_protocol.c",
    "Modules/_sqlite/row.c",
    "Modules/_sqlite/statement.c",
    "Modules/_sqlite/util.c",
};

const default_wasi_tests = [_][]const u8{
    "test_abc",
    "test_array",
    "test_base64",
    "test_binascii",
    "test_bisect",
    "test_build_details",
    "test_builtin",
    "test_cmath",
    "test_codecs",
    "test_collections",
    "test_context",
    "test_csv",
    "test_datetime",
    "test_dict",
    "test_exceptions",
    "test_functools",
    "test_getpath",
    "test_grammar",
    "test_hashlib",
    "test_heapq",
    "test_hmac",
    "test_io",
    "test_itertools",
    "test_json",
    "test_opcodes",
    "test_operator",
    "test_pathlib",
    "test_pickle",
    "test_pyexpat",
    "test_re",
    "test_selectors",
    "test_statistics",
    "test_struct",
    "test_sysconfig",
    "test_types",
    "test_typing",
    "test_unicodedata",
    "test_urllib_response",
    "test_weakref",
    "test_xml_etree",
    "test_zoneinfo",
};

/// These need -Dcoop-threads.
const threaded_wasi_tests = [_][]const u8{
    "test_concurrent_futures",
    "test_httplib",
    "test_imaplib",
    "test_poplib",
    "test_queue",
    "test_socket",
    "test_socketserver",
    "test_thread",
    "test_threading",
    "test_threading_local",
};

/// Tests for features that WASI does not have: duplicating sockets, host and
/// service names, inheritable descriptors, and some socket options.
const ignored_wasi_tests = [_][]const u8{
    "test.test_socket.BasicTCPTest*.testDup",
    "test.test_socket.BasicTCPTest*.testFromFd*",
    "test.test_socket.CreateServerTest.test_reuse_port",
    "test.test_socket.GeneralModuleTests.testCrucialConstants",
    "test.test_socket.GeneralModuleTests.testGetServBy",
    "test.test_socket.GeneralModuleTests.testGetSockOpt",
    "test.test_socket.GeneralModuleTests.testHostnameRes",
    "test.test_socket.GeneralModuleTests.testSockName",
    "test.test_socket.GeneralModuleTests.testStringToIPv4",
    "test.test_socket.GeneralModuleTests.test_host_resolution*",
    "test.test_socket.GeneralModuleTests.test_idna",
    "test.test_socket.InheritanceTest.test_dup",
    "test.test_socket.InheritanceTest.test_set_inheritable",
    "test.test_socket.NetworkConnectionAttributesTest.testFamily",
    "test.test_socket.NonblockConstantTest.test_SOCK_NONBLOCK",
    "test.test_socket.PurePythonSocketPairTest.test_injected_authentication_failure",
    "test.test_socket.SendfileUsingSendTest.test_errors",
    "test.test_socket.TestQuickackFlag.test_set_quickack",
};

pub fn build(b: *std.Build) void {
    const base_target = b.standardTargetOptions(.{
        .default_target = .{
            .cpu_arch = .wasm32,
            .os_tag = .wasip3,
        },
    });
    // CPython's Python/wasm_trampoline.c uses __builtin_wasm_test_function_pointer_signature,
    // which requires the WebAssembly GC target feature (matching configure.ac's -mgc).
    // Clang 22 currently emits an i32/i64 type mismatch in that builtin on wasm64, so
    // default call-trampoline to true on wasm32 and false on wasm64.
    const default_call_trampoline = base_target.result.cpu.arch == .wasm32;
    const call_trampoline = b.option(
        bool,
        "call-trampoline",
        "Enable PY_CALL_TRAMPOLINE via Wasm GC ref.test (default: true on wasm32, false on wasm64)",
    ) orelse default_call_trampoline;

    const app_options: component.AppOptions = .parse(b);
    const coop_threads = b.option(
        bool,
        "coop-threads",
        "Support threading with WASI 0.3 cooperative threads (default: true on wasip3, or false with -Dapp)",
    ) orelse (base_target.result.os.tag == .wasip3 and app_options.app == null);

    const target = if (base_target.result.cpu.arch.isWasm()) blk: {
        var query = base_target.query;
        if (call_trampoline) {
            query.cpu_features_add.addFeature(@backingInt(std.Target.wasm.Feature.gc));
        }
        if (coop_threads) {
            // Without both features, LLVM silently turns _Thread_local variables into
            // ordinary globals, and threads would share the current PyThreadState.
            query.cpu_features_add.addFeature(@backingInt(std.Target.wasm.Feature.atomics));
            query.cpu_features_add.addFeature(@backingInt(std.Target.wasm.Feature.bulk_memory));
        }
        break :blk b.resolveTargetQuery(query);
    } else base_target;
    const optimize = b.standardOptimizeOption(.{});

    const pydebug = b.option(bool, "pydebug", "Enable Py_DEBUG runtime checks (default: false)") orelse false;
    const test_modules = b.option(bool, "test-modules", "Include CPython C test extension modules (default: true, or false with -Dapp)") orelse (app_options.app == null);
    const wasmtime_bin = b.option([]const u8, "wasmtime", "Path to wasmtime binary for run/test steps") orelse "wasmtime";
    const host_python = b.option([]const u8, "host-python", "Path to host python3 binary for packaging step") orelse "python3";
    const package_name = b.option([]const u8, "package-name", "Bundle and root .wasm stem for `wazig build package` (default: python)") orelse "python";
    const wasmtime_args = b.option([]const []const u8, "wasmtime-arg", "Extra `wasmtime run` arg for the run step, e.g. -Sinherit-network (repeatable)") orelse &.{};
    const test_args = b.option([]const []const u8, "test-arg", "Override default test suite args passed to `python -m test` (repeatable)");
    const zlib_prefix = b.option([]const u8, "zlib-prefix", "Prefix directory containing include/ and lib/ for zlib");
    const mpdecimal_prefix = b.option([]const u8, "mpdecimal-prefix", "Prefix directory containing include/ and lib/ for libmpdec (_decimal)");
    const sqlite3_prefix = b.option([]const u8, "sqlite3-prefix", "Prefix directory containing include/ and lib/ for sqlite3 (_sqlite3)");

    const is_wasi = target.result.os.tag.isWasi();
    if (!is_wasi) {
        std.process.fatal(
            "build.zig targets WASI (e.g. -Dtarget=wasm32-wasip3 or -Dtarget=wasm64-wasip3); got '{s}'. Use configure/make for native CPython builds.",
            .{target.result.zigTriple(b.allocator) catch "non-wasi"},
        );
    }
    if (coop_threads and target.result.os.tag != .wasip3) {
        std.process.fatal("-Dcoop-threads needs a wasip3 target", .{});
    }
    const is_wasm = target.result.cpu.arch.isWasm();
    const is_wasm64 = target.result.cpu.arch == .wasm64;

    const abiflags: []const u8 = if (pydebug) "d" else "";
    const platform_name: []const u8 = "wasi";
    const multiarch: []const u8 = if (is_wasm64) "wasm64-wasi" else "wasm32-wasi";
    const wasi_os_name: []const u8 = @tagName(target.result.os.tag);
    const host_triple = b.fmt("{s}-unknown-{s}", .{
        if (is_wasm64) "wasm64" else "wasm32",
        wasi_os_name,
    });

    const soabi = b.fmt("cpython-{s}{s}-{s}", .{ py_version_nodot, abiflags, multiarch });
    const alt_soabi: ?[]const u8 = if (pydebug) b.fmt("cpython-{s}-{s}", .{ py_version_nodot, multiarch }) else null;
    const ldversion = b.fmt("{s}{s}", .{ py_version, abiflags });

    // -------------------------------------------------------------------------
    // 1. Host bootstrap: build native Programs/_freeze_module and freeze stdlib
    // -------------------------------------------------------------------------
    const freeze_module = buildFreezeModuleHost(b);
    const frozen_wf = b.addWriteFiles();
    // Copy Python/frozen.c into frozen_wf so quoted `#include "frozen_modules/..."`
    // always resolves against the freshly generated headers rather than any stale
    // in-tree Python/frozen_modules/*.h left over from an autotools build.
    const frozen_c_copy = frozen_wf.addCopyFile(b.path("Python/frozen.c"), "Python/frozen.c");
    for (frozen_modules) |spec| {
        const run_freeze = b.addRunArtifact(freeze_module);
        run_freeze.addArg(spec.name);
        run_freeze.addFileArg(b.path(spec.src));
        const out_h = run_freeze.addOutputFileArg(spec.header);
        _ = frozen_wf.addCopyFile(out_h, b.fmt("Python/frozen_modules/{s}", .{spec.header}));
    }

    // -------------------------------------------------------------------------
    // 2. Target pyconfig.h and generated Modules/config.c
    // -------------------------------------------------------------------------
    const target_pyconfig = addTargetPyconfigHeader(b, .{
        .target = target,
        .pydebug = pydebug,
        .coop_threads = coop_threads,
        .soabi = soabi,
        .alt_soabi = alt_soabi,
        .has_zlib = zlib_prefix != null,
        .has_mpdecimal = mpdecimal_prefix != null,
        .has_sqlite3 = sqlite3_prefix != null,
    });

    var active_modules: std.ArrayListUnmanaged(StaticModuleSpec) = .empty;
    active_modules.appendSlice(b.allocator, &bootstrap_modules) catch @panic("OOM");
    active_modules.appendSlice(b.allocator, &wasi_stdlib_modules) catch @panic("OOM");
    if (test_modules) {
        active_modules.appendSlice(b.allocator, &wasi_test_modules) catch @panic("OOM");
    }
    if (zlib_prefix != null) {
        active_modules.append(b.allocator, .{
            .reg_name = "zlib",
            .init_sym = "zlib",
            .sources = &.{"Modules/zlibmodule.c"},
        }) catch @panic("OOM");
    }
    if (mpdecimal_prefix != null) {
        active_modules.append(b.allocator, .{
            .reg_name = "_decimal",
            .init_sym = "_decimal",
            .sources = &.{"Modules/_decimal/_decimal.c"},
        }) catch @panic("OOM");
    }
    if (sqlite3_prefix != null) {
        active_modules.append(b.allocator, .{
            .reg_name = "_sqlite3",
            .init_sym = "_sqlite3",
            .sources = &sqlite3_sources,
        }) catch @panic("OOM");
    }

    const gen_wf = b.addWriteFiles();
    const config_c_src = generateConfigC(b.allocator, active_modules.items);
    const config_c_file = gen_wf.add("Modules/config.c", config_c_src);

    // Fallback <wasi/version.h> via addAfterIncludePath so a real toolchain header
    // wins automatically once wazig ships one.
    const wasi_compat_wf = b.addWriteFiles();
    if (is_wasi) {
        const wasi_ver_macro: []const u8 = switch (target.result.os.tag) {
            .wasip3 => "__wasip3__",
            .wasip2 => "__wasip2__",
            else => "__wasip1__",
        };
        _ = wasi_compat_wf.add("wasi/version.h", b.fmt(
            \\/* Fallback <wasi/version.h> generated by build.zig. */
            \\#ifndef _WASI_VERSION_H
            \\#define _WASI_VERSION_H
            \\#if !defined(__wasip1__) && !defined(__wasip2__) && !defined(__wasip3__)
            \\#define {s} 1
            \\#endif
            \\#ifndef __wasi_sdk_version__
            \\#define __wasi_sdk_version__ "34.0"
            \\#endif
            \\#endif
            \\
        , .{wasi_ver_macro}));
    }

    // -------------------------------------------------------------------------
    // 3. Static library: libpython.a
    // -------------------------------------------------------------------------
    const libpython_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .single_threaded = !coop_threads,
    });
    // Put frozen_wf BEFORE b.path(".") so `#include "Python/frozen_modules/getpath.h"`
    // always resolves to generated headers even if stale in-tree frozen_modules/*.h exist.
    libpython_mod.addConfigHeader(target_pyconfig);
    libpython_mod.addIncludePath(frozen_wf.getDirectory());
    libpython_mod.addIncludePath(frozen_wf.getDirectory().path(b, "Python"));
    libpython_mod.addIncludePath(b.path("Include"));
    libpython_mod.addIncludePath(b.path("Include/internal"));
    libpython_mod.addIncludePath(b.path("Include/internal/mimalloc"));
    libpython_mod.addIncludePath(b.path("Modules"));
    libpython_mod.addIncludePath(b.path("Modules/_io"));
    libpython_mod.addIncludePath(b.path("Modules/_hacl"));
    libpython_mod.addIncludePath(b.path("Modules/_hacl/include"));
    libpython_mod.addIncludePath(b.path("Modules/expat"));
    if (sqlite3_prefix != null) {
        libpython_mod.addIncludePath(b.path("Modules/_sqlite"));
    }
    libpython_mod.addIncludePath(b.path("."));
    libpython_mod.addAfterIncludePath(wasi_compat_wf.getDirectory());

    const base_flags = buildCommonCFlags(b.allocator, is_wasi, is_wasm and call_trampoline, pydebug, zlib_prefix != null);
    // wazig always defines the macro for wasip3, and sys._wasi_info reports it.
    const common_flags = if (coop_threads) base_flags else appendFlags(b.allocator, base_flags, &.{"-U__wasi_cooperative_threads__"});
    const core_flags = appendFlags(b.allocator, common_flags, &.{"-DPy_BUILD_CORE"});
    const builtin_flags = appendFlags(b.allocator, common_flags, &.{"-DPy_BUILD_CORE_BUILTIN"});
    const hacl_flags = appendFlags(b.allocator, builtin_flags, &.{
        "-D_BSD_SOURCE",
        "-D_DEFAULT_SOURCE",
    });
    const expat_lib_flags = appendFlags(b.allocator, common_flags, &.{
        "-DHAVE_EXPAT_CONFIG_H=1",
    });

    // Core CPython sources
    libpython_mod.addCSourceFiles(.{ .files = &parser_sources, .flags = core_flags });
    libpython_mod.addCSourceFiles(.{ .files = &object_sources, .flags = core_flags });
    libpython_mod.addCSourceFiles(.{ .files = &python_core_sources, .flags = core_flags });

    if (is_wasm and call_trampoline) {
        libpython_mod.addCSourceFile(.{
            .file = b.path("Python/wasm_trampoline.c"),
            .flags = core_flags,
        });
    }
    if (is_wasi) {
        libpython_mod.addCSourceFile(.{
            .file = b.path("Python/dup2.c"),
            .flags = core_flags,
        });
    }

    // Per-file macro-configured core files
    libpython_mod.addCSourceFile(.{
        .file = b.path("Python/getplatform.c"),
        .flags = appendFlags(b.allocator, core_flags, &.{
            b.fmt("-DPLATFORM=\"{s}\"", .{platform_name}),
        }),
    });
    libpython_mod.addCSourceFile(.{
        .file = b.path("Python/sysmodule.c"),
        .flags = appendFlags(b.allocator, core_flags, &.{
            b.fmt("-DABIFLAGS=\"{s}\"", .{abiflags}),
            b.fmt("-DMULTIARCH=\"{s}\"", .{multiarch}),
        }),
    });
    libpython_mod.addCSourceFile(.{
        .file = b.path("Modules/getpath.c"),
        .flags = appendFlags(b.allocator, core_flags, &.{
            "-DPYTHONPATH=\"\"",
            "-DPREFIX=\"/\"",
            "-DEXEC_PREFIX=\"/\"",
            b.fmt("-DVERSION=\"{s}\"", .{py_version}),
            "-DVPATH=\"../..\"",
            "-DPLATLIBDIR=\"lib\"",
            "-DPYTHONFRAMEWORK=\"\"",
        }),
    });
    libpython_mod.addCSourceFile(.{
        .file = b.path("Modules/getbuildinfo.c"),
        .flags = appendFlags(b.allocator, core_flags, &.{
            "-DGITVERSION=\"\"",
            "-DGITTAG=\"\"",
            "-DGITBRANCH=\"main\"",
        }),
    });
    libpython_mod.addCSourceFile(.{
        .file = frozen_c_copy,
        .flags = core_flags,
    });
    libpython_mod.addCSourceFile(.{
        .file = config_c_file,
        .flags = core_flags,
    });

    // Bundled Expat and HACL*
    libpython_mod.addCSourceFiles(.{ .files = &expat_sources, .flags = expat_lib_flags });
    libpython_mod.addCSourceFiles(.{ .files = &hacl_sources, .flags = hacl_flags });

    // Static stdlib & test extension modules
    for (active_modules.items) |mod| {
        const mod_flags = if (mod.is_limited_api)
            common_flags
        else if (mod.is_hacl)
            hacl_flags
        else if (std.mem.eql(u8, mod.reg_name, "binascii") and zlib_prefix != null)
            appendFlags(b.allocator, builtin_flags, &.{"-DUSE_ZLIB_CRC32"})
        else
            builtin_flags;
        libpython_mod.addCSourceFiles(.{ .files = mod.sources, .flags = mod_flags });
    }

    // Optional external dependency search paths and libraries
    if (zlib_prefix) |prefix| {
        libpython_mod.addIncludePath(.{ .cwd_relative = b.fmt("{s}/include", .{prefix}) });
        libpython_mod.addLibraryPath(.{ .cwd_relative = b.fmt("{s}/lib", .{prefix}) });
        libpython_mod.linkSystemLibrary("z", .{});
    }
    if (mpdecimal_prefix) |prefix| {
        libpython_mod.addIncludePath(.{ .cwd_relative = b.fmt("{s}/include", .{prefix}) });
        libpython_mod.addLibraryPath(.{ .cwd_relative = b.fmt("{s}/lib", .{prefix}) });
        libpython_mod.linkSystemLibrary("mpdec", .{});
    }
    if (sqlite3_prefix) |prefix| {
        libpython_mod.addIncludePath(.{ .cwd_relative = b.fmt("{s}/include", .{prefix}) });
        libpython_mod.addLibraryPath(.{ .cwd_relative = b.fmt("{s}/lib", .{prefix}) });
        libpython_mod.linkSystemLibrary("sqlite3", .{});
    }

    const libpython = b.addLibrary(.{
        .linkage = .static,
        .name = "python",
        .root_module = libpython_mod,
    });
    b.installArtifact(libpython);
    // Also install versioned archive name matching CPython sysconfig LIBRARY / build-details.json.
    const install_versioned_lib = b.addInstallLibFile(
        libpython.getEmittedBin(),
        b.fmt("libpython{s}.a", .{ldversion}),
    );
    b.getInstallStep().dependOn(&install_versioned_lib.step);

    // -------------------------------------------------------------------------
    // 4. Executable: python.wasm (or native python)
    // -------------------------------------------------------------------------
    const python_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .single_threaded = !coop_threads,
    });
    python_mod.addConfigHeader(target_pyconfig);
    python_mod.addIncludePath(b.path("Include"));
    python_mod.addIncludePath(b.path("Include/internal"));
    if (is_wasi) {
        // Wasmtime strips directory components from argv[0] unless --argv0 is passed.
        // Provide a tiny WASI entrypoint so `wasmtime run --dir .::/ zig-out/bin/python.wasm`
        // finds /zig-out/bin/pybuilddir.txt and /Lib without modifying upstream Programs/python.c
        // or Modules/getpath.py, while packaged bundles (/lib/python3.16/os.py) stay untouched.
        const wasi_main_c = gen_wf.add("Programs/wasi_main.c", b.fmt(
            \\#include "Python.h"
            \\#include <stdlib.h>
            \\#include <string.h>
            \\#include <unistd.h>
            \\
            \\int main(int argc, char **argv) {{
            \\    if (argc > 0 && argv[0] != NULL && strchr(argv[0], '/') == NULL) {{
            \\        if (access("/lib/python{s}/os.py", F_OK) != 0 &&
            \\            access("/zig-out/bin/pybuilddir.txt", F_OK) == 0 &&
            \\            access("/Lib/os.py", F_OK) == 0) {{
            \\            char **new_argv = (char **)malloc(((size_t)argc + 1) * sizeof(char *));
            \\            if (new_argv != NULL) {{
            \\                new_argv[0] = "/zig-out/bin/python.wasm";
            \\                for (int i = 1; i < argc; i++) {{
            \\                    new_argv[i] = argv[i];
            \\                }}
            \\                new_argv[argc] = NULL;
            \\                int rc = Py_BytesMain(argc, new_argv);
            \\                free(new_argv);
            \\                return rc;
            \\            }}
            \\        }}
            \\    }}
            \\    return Py_BytesMain(argc, argv);
            \\}}
            \\
        , .{py_version}));
        python_mod.addCSourceFile(.{
            .file = wasi_main_c,
            .flags = core_flags,
        });
    } else {
        python_mod.addCSourceFile(.{
            .file = b.path("Programs/python.c"),
            .flags = core_flags,
        });
    }
    python_mod.linkLibrary(libpython);

    const python_exe = b.addExecutable(.{
        .name = "python",
        .root_module = python_mod,
        // LLD cannot link wazig's cooperative threads.
        .use_llvm = if (coop_threads) false else null,
        .use_lld = if (coop_threads) false else null,
    });
    if (is_wasm) {
        python_exe.stack_size = 16 * 1024 * 1024;
        python_exe.initial_memory = 40 * 1024 * 1024;
    }
    b.installArtifact(python_exe);

    // -------------------------------------------------------------------------
    // 5. Generated metadata: _sysconfigdata, _sysconfig_vars, build-details.json,
    //    pybuilddir.txt, and installed C-API headers (Include/ + pyconfig.h)
    // -------------------------------------------------------------------------
    const meta_wf = b.addWriteFiles();
    const sysconfig_mod_name = b.fmt("_sysconfigdata_{s}_{s}_{s}", .{ abiflags, platform_name, multiarch });
    const sysconfig_vars_name = b.fmt("_sysconfig_vars_{s}_{s}_{s}.json", .{ abiflags, platform_name, multiarch });
    const lib_rel_dir = b.fmt("lib/python{s}", .{py_version});

    const sysconfig_opts: SysconfigOpts = .{
        .abiflags = abiflags,
        .ldversion = ldversion,
        .platform_name = platform_name,
        .multiarch = multiarch,
        .soabi = soabi,
        .alt_soabi = alt_soabi,
        .pydebug = pydebug,
        .coop_threads = coop_threads,
        .is_wasm64 = is_wasm64,
        .host_triple = host_triple,
    };
    const sysconfig_py_content = generateSysconfigDataPy(b.allocator, sysconfig_opts);
    const sysconfig_json_content = generateSysconfigVarsJson(b.allocator, sysconfig_opts);
    const build_details_content = generateBuildDetailsJson(b.allocator, .{
        .abiflags = abiflags,
        .ldversion = ldversion,
        .platform_name = platform_name,
        .multiarch = multiarch,
        .is_wasm64 = is_wasm64,
    });

    const sysconfig_py_rel = b.fmt("{s}/{s}.py", .{ lib_rel_dir, sysconfig_mod_name });
    const sysconfig_json_rel = b.fmt("{s}/{s}", .{ lib_rel_dir, sysconfig_vars_name });
    const build_details_rel = b.fmt("{s}/build-details.json", .{lib_rel_dir});

    const sysconfig_py_file = meta_wf.add(sysconfig_py_rel, sysconfig_py_content);
    const sysconfig_json_file = meta_wf.add(sysconfig_json_rel, sysconfig_json_content);
    const build_details_file = meta_wf.add(build_details_rel, build_details_content);
    const pybuilddir_file = meta_wf.add("bin/pybuilddir.txt", b.fmt("../{s}\n", .{lib_rel_dir}));

    const install_sysconfig_py = b.addInstallFile(sysconfig_py_file, sysconfig_py_rel);
    const install_sysconfig_json = b.addInstallFile(sysconfig_json_file, sysconfig_json_rel);
    const install_build_details = b.addInstallFile(build_details_file, build_details_rel);
    const install_pybuilddir = b.addInstallFile(pybuilddir_file, "bin/pybuilddir.txt");
    const install_include_dir = b.addInstallDirectory(.{
        .source_dir = b.path("Include"),
        .install_dir = .header,
        .install_subdir = b.fmt("python{s}", .{ldversion}),
    });
    const install_pyconfig_h = b.addInstallFile(target_pyconfig.getOutputFile(), b.fmt("include/python{s}/pyconfig.h", .{ldversion}));

    b.getInstallStep().dependOn(&install_sysconfig_py.step);
    b.getInstallStep().dependOn(&install_sysconfig_json.step);
    b.getInstallStep().dependOn(&install_build_details.step);
    b.getInstallStep().dependOn(&install_pybuilddir.step);
    b.getInstallStep().dependOn(&install_include_dir.step);
    b.getInstallStep().dependOn(&install_pyconfig_h.step);

    // -------------------------------------------------------------------------
    // 6. Run & test steps via Wasmtime (CWD- and --prefix-independent)
    // -------------------------------------------------------------------------
    const run_step = b.step("run", "Run python.wasm under Wasmtime (pass args after --)");
    const run_cmd = addWasmtimeRun(b, wasmtime_bin, meta_wf, python_exe, wasmtime_args);
    run_cmd.addPassthruArgs();
    run_step.dependOn(&run_cmd.step);

    const test_step = b.step("test", "Run CPython WASI regression tests under Wasmtime");
    const test_cmd = addWasmtimeRun(b, wasmtime_bin, meta_wf, python_exe, &.{
        "-S", "inherit-network=y", "-S", "allow-ip-name-lookup=y",
    });
    test_cmd.addArgs(&.{ "-m", "test" });
    if (test_args) |args| {
        test_cmd.addArgs(args);
    } else {
        test_cmd.addArgs(&default_wasi_tests);
        if (coop_threads) {
            test_cmd.addArgs(&threaded_wasi_tests);
            test_cmd.addArgs(&.{ "-u", "network" });
            for (ignored_wasi_tests) |name| test_cmd.addArgs(&.{ "--ignore", name });
        }
    }
    test_cmd.addPassthruArgs();
    test_step.dependOn(&test_cmd.step);

    // -------------------------------------------------------------------------
    // 7. Self-contained release packaging (`wazig build package`)
    // -------------------------------------------------------------------------
    const package_step = b.step("package", "Package self-contained .tar.zst and .tar.zst.ghr release artifacts");
    const pkg_cmd = b.addSystemCommand(&.{host_python});
    // `addDirectoryArg` hashes the directory path string rather than recursive
    // file contents, so mark the step side-effecting so edits under Lib/ or
    // Include/ always repackage (compiled artifacts remain cached by Zig).
    pkg_cmd.has_side_effects = true;
    pkg_cmd.addFileArg(b.path("Platforms/WASI/_zig_package.py"));
    pkg_cmd.addArgs(&.{ "--name", package_name });
    pkg_cmd.addArg("--wasm");
    pkg_cmd.addArtifactArg(python_exe);
    pkg_cmd.addArg("--libpython");
    pkg_cmd.addArtifactArg(libpython);
    pkg_cmd.addArg("--pyconfig");
    pkg_cmd.addFileArg(target_pyconfig.getOutputFile());
    pkg_cmd.addArg("--sysconfig-py");
    pkg_cmd.addFileArg(sysconfig_py_file);
    pkg_cmd.addArg("--sysconfig-json");
    pkg_cmd.addFileArg(sysconfig_json_file);
    pkg_cmd.addArg("--build-details");
    pkg_cmd.addFileArg(build_details_file);
    pkg_cmd.addArg("--lib-dir");
    pkg_cmd.addDirectoryArg(b.path("Lib"));
    pkg_cmd.addArg("--include-dir");
    pkg_cmd.addDirectoryArg(b.path("Include"));
    pkg_cmd.addArg("--license");
    pkg_cmd.addFileArg(b.path("LICENSE"));
    pkg_cmd.addArg("--wasmtime-toml");
    pkg_cmd.addFileArg(b.path("Platforms/WASI/wasmtime.toml"));
    pkg_cmd.addArgs(&.{
        "--py-version",
        py_version,
        "--target-arch",
        if (is_wasm64) "wasm64" else "wasm32",
    });
    pkg_cmd.addArg("--out-archive");
    const out_archive = pkg_cmd.addOutputFileArg(b.fmt("{s}.tar.zst", .{package_name}));
    pkg_cmd.addArg("--out-sidecar");
    const out_sidecar = pkg_cmd.addOutputFileArg(b.fmt("{s}.tar.zst.ghr", .{package_name}));

    const install_archive = b.addInstallFile(out_archive, b.fmt("dist/{s}.tar.zst", .{package_name}));
    const install_sidecar = b.addInstallFile(out_sidecar, b.fmt("dist/{s}.tar.zst.ghr", .{package_name}));
    package_step.dependOn(&install_archive.step);
    package_step.dependOn(&install_sidecar.step);

    // -------------------------------------------------------------------------
    // 8. Python apps as WASI components (`wazig build component`)
    // -------------------------------------------------------------------------
    component.addSteps(b, app_options, .{
        .target = target,
        .optimize = optimize,
        .libpython = libpython,
        .pyconfig = target_pyconfig,
        .c_flags = common_flags,
        .coop_threads = coop_threads,
        .wasmtime = wasmtime_bin,
        .python_exe = python_exe,
        .build_dir = meta_wf.getDirectory(),
    });
}

fn addWasmtimeRun(
    b: *std.Build,
    wasmtime_bin: []const u8,
    meta_wf: *std.Build.Step.WriteFile,
    python_exe: *std.Build.Step.Compile,
    wasmtime_args: []const []const u8,
) *std.Build.Step.Run {
    const cmd = b.addSystemCommand(&.{
        wasmtime_bin,
        "run",
        "--config",
    });
    cmd.setCwd(b.path("."));
    cmd.addFileArg(b.path("Platforms/WASI/wasmtime.toml"));
    cmd.addArgs(wasmtime_args);
    cmd.addArgs(&.{ "--dir", ".::/" });
    cmd.addDirectoryArg2(meta_wf.getDirectory(), .{ .prefix = "--dir=", .suffix = "::/zig-out" });
    cmd.addArgs(&.{ "--argv0", "/zig-out/bin/python.wasm" });
    cmd.addArtifactArg(python_exe);
    return cmd;
}

fn buildCommonCFlags(
    allocator: std.mem.Allocator,
    is_wasi: bool,
    enable_call_trampoline: bool,
    pydebug: bool,
    has_zlib: bool,
) []const []const u8 {
    var flags: std.ArrayListUnmanaged([]const u8) = .empty;
    flags.appendSlice(allocator, &.{
        "-std=c11",
        "-fno-strict-aliasing",
        "-fwrapv",
        "-fno-sanitize=undefined",
        "-Wno-unused-parameter",
        "-Wno-missing-field-initializers",
        "-Wno-sign-compare",
        "-Wno-unused-variable",
        "-Wno-deprecated-declarations",
        "-Wno-int-conversion",
        "-Wno-pointer-bool-conversion",
        "-Wno-date-time",
    }) catch @panic("OOM");
    if (!pydebug) {
        flags.append(allocator, "-DNDEBUG") catch @panic("OOM");
    }
    if (enable_call_trampoline) {
        flags.appendSlice(allocator, &.{
            "-DPY_CALL_TRAMPOLINE",
            "-mgc",
        }) catch @panic("OOM");
    }
    if (is_wasi) {
        flags.appendSlice(allocator, &.{
            "-D_WASI_EMULATED_SIGNAL=1",
            "-D_WASI_EMULATED_GETPID=1",
            "-D_WASI_EMULATED_PROCESS_CLOCKS=1",
            "-D_WASI_EMULATED_MMAN=1",
        }) catch @panic("OOM");
    }
    if (has_zlib) {
        flags.append(allocator, "-DHAVE_ZLIB_COPY=1") catch @panic("OOM");
    }
    return flags.items;
}

fn appendFlags(
    allocator: std.mem.Allocator,
    base: []const []const u8,
    extra: []const []const u8,
) []const []const u8 {
    var out: std.ArrayListUnmanaged([]const u8) = .empty;
    out.ensureTotalCapacity(allocator, base.len + extra.len) catch @panic("OOM");
    out.appendSliceAssumeCapacity(base);
    out.appendSliceAssumeCapacity(extra);
    return out.items;
}

fn buildFreezeModuleHost(b: *std.Build) *std.Build.Step.Compile {
    const host = b.graph.host;
    const host_pyconfig = addHostPyconfigHeader(b, host);

    const wf = b.addWriteFiles();
    const config_bootstrap_src = generateConfigC(b.allocator, &bootstrap_modules);
    const config_bootstrap_file = wf.add("Modules/config_bootstrap.c", config_bootstrap_src);

    const host_platform: []const u8 = switch (host.result.os.tag) {
        .linux => "linux",
        .macos => "darwin",
        else => "posix",
    };

    const mod = b.createModule(.{
        .target = host,
        .optimize = .ReleaseFast,
        .link_libc = true,
    });
    mod.addConfigHeader(host_pyconfig);
    mod.addIncludePath(b.path("Include"));
    mod.addIncludePath(b.path("Include/internal"));
    mod.addIncludePath(b.path("Include/internal/mimalloc"));
    mod.addIncludePath(b.path("Modules"));
    mod.addIncludePath(b.path("Modules/_io"));
    mod.addIncludePath(b.path("."));

    const common = buildCommonCFlags(b.allocator, false, false, false, false);
    const core = appendFlags(b.allocator, common, &.{"-DPy_BUILD_CORE"});
    const builtin = appendFlags(b.allocator, common, &.{"-DPy_BUILD_CORE_BUILTIN"});

    mod.addCSourceFiles(.{ .files = &parser_sources, .flags = core });
    mod.addCSourceFiles(.{ .files = &object_sources, .flags = core });
    mod.addCSourceFiles(.{ .files = &python_core_sources, .flags = core });
    mod.addCSourceFile(.{ .file = b.path("Programs/_freeze_module.c"), .flags = core });
    mod.addCSourceFile(.{ .file = b.path("Modules/getpath_noop.c"), .flags = core });
    mod.addCSourceFile(.{ .file = config_bootstrap_file, .flags = core });
    mod.addCSourceFile(.{
        .file = b.path("Python/getplatform.c"),
        .flags = appendFlags(b.allocator, core, &.{b.fmt("-DPLATFORM=\"{s}\"", .{host_platform})}),
    });
    mod.addCSourceFile(.{
        .file = b.path("Python/sysmodule.c"),
        .flags = appendFlags(b.allocator, core, &.{ "-DABIFLAGS=\"\"", "-DMULTIARCH=\"\"" }),
    });
    mod.addCSourceFile(.{
        .file = b.path("Modules/getbuildinfo.c"),
        .flags = appendFlags(b.allocator, core, &.{ "-DGITVERSION=\"\"", "-DGITTAG=\"\"", "-DGITBRANCH=\"main\"" }),
    });

    for (bootstrap_modules) |bm| {
        mod.addCSourceFiles(.{ .files = bm.sources, .flags = builtin });
    }

    return b.addExecutable(.{
        .name = "_freeze_module",
        .root_module = mod,
    });
}

fn generateConfigC(allocator: std.mem.Allocator, modules: []const StaticModuleSpec) []const u8 {
    var buf: std.ArrayListUnmanaged(u8) = .empty;

    buf.appendSlice(allocator,
        \\/* Generated automatically by build.zig. */
        \\#include "Python.h"
        \\
        \\#ifdef __cplusplus
        \\extern "C" {
        \\#endif
        \\
        \\
    ) catch @panic("OOM");

    for (modules) |m| {
        buf.print(allocator, "extern PyObject* PyInit_{s}(void);\n", .{m.init_sym}) catch @panic("OOM");
    }

    buf.appendSlice(allocator,
        \\extern PyObject* PyMarshal_Init(void);
        \\extern PyObject* PyInit__imp(void);
        \\extern PyObject* PyInit_gc(void);
        \\extern PyObject* PyInit__ast(void);
        \\extern PyObject* PyInit__tokenize(void);
        \\extern PyObject* PyInit__contextvars(void);
        \\extern PyObject* _PyWarnings_Init(void);
        \\extern PyObject* PyInit__string(void);
        \\
        \\struct _inittab _PyImport_Inittab[] = {
        \\
    ) catch @panic("OOM");

    for (modules) |m| {
        buf.print(allocator, "    {{\"{s}\", PyInit_{s}}},\n", .{ m.reg_name, m.init_sym }) catch @panic("OOM");
    }

    buf.appendSlice(allocator,
        \\    {"marshal", PyMarshal_Init},
        \\    {"_imp", PyInit__imp},
        \\    {"_ast", PyInit__ast},
        \\    {"_tokenize", PyInit__tokenize},
        \\    {"builtins", NULL},
        \\    {"sys", NULL},
        \\    {"gc", PyInit_gc},
        \\    {"_contextvars", PyInit__contextvars},
        \\    {"_warnings", _PyWarnings_Init},
        \\    {"_string", PyInit__string},
        \\    {0, 0}
        \\};
        \\
        \\#ifdef __cplusplus
        \\}
        \\#endif
        \\
    ) catch @panic("OOM");

    return buf.items;
}

const TargetPyconfigOptions = struct {
    target: std.Build.ResolvedTarget,
    pydebug: bool,
    coop_threads: bool,
    soabi: []const u8,
    alt_soabi: ?[]const u8,
    has_zlib: bool,
    has_mpdecimal: bool,
    has_sqlite3: bool,
};

fn addTargetPyconfigHeader(b: *std.Build, opts: TargetPyconfigOptions) *std.Build.Step.ConfigHeader {
    const is_64 = opts.target.result.ptrBitWidth() == 64;
    const ptr_size: i64 = if (is_64) 8 else 4;
    const long_size: i64 = if (is_64) 8 else 4;
    const is_wasi = opts.target.result.os.tag.isWasi();
    const has_sockets: ?i64 = if (opts.target.result.os.tag == .wasip3) 1 else null;
    const support_tier: i64 = if (is_wasi and !is_64) 2 else 0;

    const ch = b.addConfigHeader(.{
        .style = .{ .autoconf_undef = b.path("pyconfig.h.in") },
        .include_path = "pyconfig.h",
    }, .{});
    defaultUndefAllFromPyconfigTemplate(ch);
    ch.addValues(.{
        // Package metadata
        .PACKAGE_NAME = "python",
        .PACKAGE_TARNAME = "python",
        .PACKAGE_VERSION = py_version,
        .PACKAGE_STRING = "python " ++ py_version,
        .PACKAGE_BUGREPORT = "https://github.com/python/cpython/issues/",
        .PACKAGE_URL = "",
        .PY_SUPPORT_TIER = support_tier,
        .SOABI_PLATFORM = if (is_wasi) (if (is_64) "wasm64-wasi" else "wasm32-wasi") else "linux",
        .ALT_SOABI = opts.alt_soabi,
        ._PYTHONFRAMEWORK = "",

        // Debug / allocator / interpreter features
        .Py_DEBUG = if (opts.pydebug) @as(?i64, 1) else null,
        .WITH_DOC_STRINGS = 1,
        .WITH_PYMALLOC = null,
        .WITH_MIMALLOC = null,
        .WITH_DECIMAL_CONTEXTVAR = 1,
        .PY_BUILTIN_HASHLIB_HASHES = "md5,sha1,sha2,sha3,blake2",
        .PY_COERCE_C_LOCALE = 1,
        .PYLONG_BITS_IN_DIGIT = 30,
        .DOUBLE_IS_LITTLE_ENDIAN_IEEE754 = 1,
        .HAVE_COMPUTED_GOTOS = 1,
        .USE_COMPUTED_GOTOS = 1,
        .RETSIGTYPE = .void,
        ._Py_STACK_GROWS_DOWN = 1,

        // Feature test macros and WASI emulation
        .STDC_HEADERS = 1,
        ._GNU_SOURCE = 1,
        ._POSIX_C_SOURCE = 200809,
        ._XOPEN_SOURCE = 700,
        ._XOPEN_SOURCE_EXTENDED = 1,
        ._BSD_SOURCE = 1,
        ._WASI_EMULATED_SIGNAL = if (is_wasi) @as(?i64, 1) else null,
        ._WASI_EMULATED_GETPID = if (is_wasi) @as(?i64, 1) else null,
        ._WASI_EMULATED_PROCESS_CLOCKS = if (is_wasi) @as(?i64, 1) else null,

        // Without cooperative threads, use CPython's own pthread stubs
        .HAVE_PTHREAD_STUBS = if (opts.coop_threads) null else @as(?i64, 1),
        .HAVE_PTHREAD_H = if (opts.coop_threads) @as(?i64, 1) else null,
        .HAVE_PTHREAD_CONDATTR_SETCLOCK = if (opts.coop_threads) @as(?i64, 1) else null,
        .POSIX_SEMAPHORES_NOT_ENABLED = 1,
        .PTHREAD_KEY_T_IS_COMPATIBLE_WITH_INT = 1,

        // Type sizes & alignments (wasm32-wasip3 vs wasm64-wasip3)
        .SIZEOF__BOOL = 1,
        .SIZEOF_SHORT = 2,
        .SIZEOF_INT = 4,
        .SIZEOF_LONG = long_size,
        .SIZEOF_LONG_LONG = 8,
        .SIZEOF_FLOAT = 4,
        .SIZEOF_DOUBLE = 8,
        .SIZEOF_LONG_DOUBLE = 16,
        .SIZEOF_VOID_P = ptr_size,
        .SIZEOF_SIZE_T = ptr_size,
        .SIZEOF_UINTPTR_T = ptr_size,
        .SIZEOF_OFF_T = 8,
        .SIZEOF_TIME_T = 8,
        .SIZEOF_PID_T = 4,
        .SIZEOF_FPOS_T = 16,
        .SIZEOF_WCHAR_T = 4,
        .SIZEOF_PTHREAD_T = ptr_size,
        .SIZEOF_PTHREAD_KEY_T = 4,
        .ALIGNOF_LONG = long_size,
        .ALIGNOF_SIZE_T = ptr_size,
        .ALIGNOF_MAX_ALIGN_T = 16,

        // Compiler / C11 capabilities
        .HAVE_BUILTIN_ATOMIC = 1,
        .HAVE_STD_ATOMIC = 1,
        .HAVE_GCC_UINT128_T = 1,
        .HAVE___UINT128_T = 1,
        .HAVE_LONG_DOUBLE = 1,
        .HAVE_CLOCK_T = 1,
        .HAVE_SSIZE_T = 1,
        .HAVE_SOCKLEN_T = 1,
        .HAVE_LARGEFILE_SUPPORT = if (!is_64) @as(?i64, 1) else null,

        // Standard and POSIX headers present in wazig's wasm-wasi-musl
        .HAVE_ALLOCA_H = 1,
        .HAVE_DIRENT_H = 1,
        .HAVE_ENDIAN_H = 1,
        .HAVE_ERRNO_H = 1,
        .HAVE_FCNTL_H = 1,
        .HAVE_INTTYPES_H = 1,
        .HAVE_LANGINFO_H = 1,
        .HAVE_POLL_H = 1,
        .HAVE_SCHED_H = 1,
        .HAVE_SETJMP_H = 1,
        .HAVE_SIGNAL_H = 1,
        .HAVE_STDINT_H = 1,
        .HAVE_STDIO_H = 1,
        .HAVE_STDLIB_H = 1,
        .HAVE_STRINGS_H = 1,
        .HAVE_STRING_H = 1,
        .HAVE_SYSEXITS_H = 1,
        .HAVE_SYS_FILE_H = 1,
        .HAVE_SYS_IOCTL_H = 1,
        .HAVE_SYS_MMAN_H = 1,
        .HAVE_SYS_PARAM_H = 1,
        .HAVE_SYS_POLL_H = 1,
        .HAVE_SYS_RANDOM_H = 1,
        .HAVE_SYS_SELECT_H = 1,
        .HAVE_SYS_SOCKET_H = 1,
        .HAVE_SYS_STAT_H = 1,
        .HAVE_SYS_TIMES_H = 1,
        .HAVE_SYS_TIME_H = 1,
        .HAVE_SYS_TYPES_H = 1,
        .HAVE_SYS_UIO_H = 1,
        .HAVE_SYS_UTSNAME_H = 1,
        .HAVE_UNISTD_H = 1,
        .HAVE_UTIME_H = 1,
        .HAVE_WCHAR_H = 1,
        .HAVE_NETINET_IN_H = 1,
        .SYS_SELECT_WITH_SYS_TIME = 1,

        // Struct members & dirent
        .HAVE_DIRENT_D_TYPE = 1,
        .HAVE_STAT_TV_NSEC = 1,
        .HAVE_STRUCT_STAT_ST_BLKSIZE = 1,
        .HAVE_STRUCT_STAT_ST_BLOCKS = 1,
        .HAVE_STRUCT_STAT_ST_RDEV = 1,
        .HAVE_SOCKADDR_STORAGE = 1,
        .HAVE_DECL_TZNAME = null,
        .HAVE_TZNAME = null,

        // Math functions
        .HAVE_ACOSH = 1,
        .HAVE_ASINH = 1,
        .HAVE_ATANH = 1,
        .HAVE_ERF = 1,
        .HAVE_ERFC = 1,
        .HAVE_EXPM1 = 1,
        .HAVE_LOG1P = 1,
        .HAVE_LOG2 = 1,

        // Sockets and DNS over wasi:sockets, which WASI 0.3 targets have
        .ENABLE_IPV6 = has_sockets,
        .HAVE_ADDRINFO = has_sockets,
        .HAVE_BIND = has_sockets,
        .HAVE_CONNECT = has_sockets,
        .HAVE_GAI_STRERROR = has_sockets,
        .HAVE_GETADDRINFO = has_sockets,
        .HAVE_GETNAMEINFO = has_sockets,
        .HAVE_GETPEERNAME = has_sockets,
        .HAVE_GETSOCKNAME = has_sockets,
        .HAVE_LISTEN = has_sockets,
        .HAVE_NETDB_H = has_sockets,
        .HAVE_RECVFROM = has_sockets,
        .HAVE_SENDTO = has_sockets,
        .HAVE_SETSOCKOPT = has_sockets,
        .HAVE_SOCKET = has_sockets,

        // Supported WASI libc functions (from wazig's libzigc.a)
        .HAVE_ACCEPT = 1,
        .HAVE_ACCEPT4 = 1,
        .HAVE_CLOCK = 1,
        .HAVE_CLOCK_GETRES = 1,
        .HAVE_CLOCK_GETTIME = 1,
        .HAVE_CLOCK_NANOSLEEP = 1,
        .HAVE_DIRFD = 1,
        .HAVE_EXPLICIT_BZERO = 1,
        .HAVE_FACCESSAT = 1,
        .HAVE_FDATASYNC = 1,
        .HAVE_FPATHCONF = 1,
        .HAVE_FSEEKO = 1,
        .HAVE_FSTATAT = 1,
        .HAVE_FSYNC = 1,
        .HAVE_FTELLO = 1,
        .HAVE_FTRUNCATE = 1,
        .HAVE_FUTIMENS = 1,
        .HAVE_GETC_UNLOCKED = null,
        .HAVE_GETENTROPY = 1,
        .HAVE_GETPAGESIZE = 1,
        .HAVE_GETPID = 1,
        .HAVE_GETRANDOM = null,
        .HAVE_HTOLE64 = 1,
        .HAVE_INET_ATON = 1,
        .HAVE_INET_NTOA = null,
        .HAVE_INET_PTON = 1,
        .HAVE_LINK = 1,
        .HAVE_LINKAT = 1,
        .HAVE_LSTAT = 1,
        .HAVE_MBRTOWC = 1,
        .HAVE_MEMRCHR = 1,
        .HAVE_MKDIRAT = 1,
        .HAVE_MKTIME = 1,
        .HAVE_NANOSLEEP = 1,
        .HAVE_OPENAT = 1,
        .HAVE_OPENDIR = 1,
        .HAVE_PATHCONF = 1,
        .HAVE_POLL = 1,
        .HAVE_POSIX_FADVISE = 1,
        .HAVE_POSIX_FALLOCATE = 1,
        .HAVE_PREAD = 1,
        .HAVE_PWRITE = 1,
        .HAVE_READLINK = 1,
        .HAVE_READLINKAT = 1,
        .HAVE_REALPATH = 1,
        .HAVE_RENAMEAT = 1,
        .HAVE_SETLOCALE = 1,
        .HAVE_SETVBUF = 1,
        .HAVE_SHUTDOWN = 1,
        .HAVE_SNPRINTF = 1,
        .HAVE_STRFTIME = 1,
        .HAVE_STRLCPY = 1,
        .HAVE_STRSIGNAL = 1,
        .HAVE_SYMLINK = 1,
        .HAVE_SYMLINKAT = 1,
        .HAVE_SYSCONF = 1,
        .HAVE_TIMEGM = 1,
        .HAVE_TIMES = 1,
        .HAVE_TMPFILE = 1,
        .HAVE_TRUNCATE = 1,
        .HAVE_UNAME = 1,
        .HAVE_UNLINKAT = 1,
        .HAVE_USABLE_WCHAR_T = 1,
        .HAVE_UTIMENSAT = 1,
        .HAVE_UTIMES = 1,
        .HAVE_WCSCOLL = 1,
        .HAVE_WCSFTIME = 1,
        .HAVE_WCSXFRM = 1,
        .HAVE_WMEMCMP = 1,
        ._Py_HAVE_STRERROR_R = 1,

        // Optional external libraries
        .HAVE_ZLIB_H = if (opts.has_zlib) @as(?i64, 1) else null,
        .HAVE_ZLIB_COPY = if (opts.has_zlib) @as(?i64, 1) else null,
        .HAVE_LIBSQLITE3 = if (opts.has_sqlite3) @as(?i64, 1) else null,
        .PY_SQLITE_HAVE_SERIALIZE = if (opts.has_sqlite3) @as(?i64, 1) else null,
        ._Py_SQLITE_HAVE_CHANGES64 = if (opts.has_sqlite3) @as(?i64, 1) else null,

        // Explicit WASI config.site-wasm32-wasi disables (kept null / #undef)
        .HAVE_DYNAMIC_LOADING = null,
        .HAVE_SYS_RESOURCE_H = null,
        .HAVE_SYS_UN_H = null,
        .HAVE_NETPACKET_PACKET_H = null,
        .HAVE_DEV_PTMX = null,
        .HAVE_DEV_PTC = null,
        .HAVE_EVENTFD = null,
        .HAVE_PIPE = null,
        .HAVE_PIPE2 = null,
        .HAVE_MKFIFO = null,
        .HAVE_MKFIFOAT = null,
        .HAVE_MKNOD = null,
        .HAVE_MKNODAT = null,
        .HAVE_MAKEDEV = null,
        .HAVE_FDOPENDIR = null,
        .HAVE_PREADV = null,
        .HAVE_READV = null,
        .HAVE_PWRITEV = null,
        .HAVE_WRITEV = null,
        .HAVE_CHMOD = null,
        .HAVE_FCHMOD = null,
        .HAVE_FCHMODAT = null,
        .HAVE_STATVFS = null,
        .HAVE_FSTATVFS = null,
        .HAVE_PTHREAD_GETCPUCLOCKID = null,
        .HAVE_DUP = null,
        .HAVE_DUP2 = null,
        .HAVE_MMAP = null,
        .HAVE_STRUCT_TM_TM_ZONE = 1,
        .HAVE_TM_ZONE = 1,
        ._Py_HAVE_ICONV = null,
    });
    return ch;
}

fn addHostPyconfigHeader(b: *std.Build, host: std.Build.ResolvedTarget) *std.Build.Step.ConfigHeader {
    const is_64 = host.result.ptrBitWidth() == 64;
    const is_linux = host.result.os.tag == .linux;
    const is_macos = host.result.os.tag == .macos;
    const ptr_size: i64 = if (is_64) 8 else 4;

    const ch = b.addConfigHeader(.{
        .style = .{ .autoconf_undef = b.path("pyconfig.h.in") },
        .include_path = "pyconfig.h",
    }, .{});
    defaultUndefAllFromPyconfigTemplate(ch);
    ch.addValues(.{
        .PACKAGE_NAME = "python",
        .PACKAGE_TARNAME = "python",
        .PACKAGE_VERSION = py_version,
        .PACKAGE_STRING = "python " ++ py_version,
        .PACKAGE_BUGREPORT = "https://github.com/python/cpython/issues/",
        .PACKAGE_URL = "",
        ._PYTHONFRAMEWORK = "",
        .WITH_DOC_STRINGS = 1,
        .PY_COERCE_C_LOCALE = 1,
        .PYLONG_BITS_IN_DIGIT = 30,
        .DOUBLE_IS_LITTLE_ENDIAN_IEEE754 = 1,
        .HAVE_COMPUTED_GOTOS = 1,
        .USE_COMPUTED_GOTOS = 1,
        .RETSIGTYPE = .void,
        ._Py_STACK_GROWS_DOWN = 1,
        .STDC_HEADERS = 1,
        ._GNU_SOURCE = 1,
        ._POSIX_C_SOURCE = 200809,
        ._XOPEN_SOURCE = 700,
        ._XOPEN_SOURCE_EXTENDED = 1,
        ._DARWIN_C_SOURCE = if (is_macos) @as(?i64, 1) else null,
        ._POSIX_THREADS = 1,
        .HAVE_PTHREAD_STUBS = null,
        .POSIX_SEMAPHORES_NOT_ENABLED = 1,
        .PTHREAD_KEY_T_IS_COMPATIBLE_WITH_INT = 1,

        .SIZEOF__BOOL = 1,
        .SIZEOF_SHORT = 2,
        .SIZEOF_INT = 4,
        .SIZEOF_LONG = ptr_size,
        .SIZEOF_LONG_LONG = 8,
        .SIZEOF_FLOAT = 4,
        .SIZEOF_DOUBLE = 8,
        .SIZEOF_LONG_DOUBLE = if (host.result.cpu.arch == .aarch64 and is_macos) @as(i64, 8) else 16,
        .SIZEOF_VOID_P = ptr_size,
        .SIZEOF_SIZE_T = ptr_size,
        .SIZEOF_UINTPTR_T = ptr_size,
        .SIZEOF_OFF_T = 8,
        .SIZEOF_TIME_T = 8,
        .SIZEOF_PID_T = 4,
        .SIZEOF_FPOS_T = if (is_macos) @as(i64, 8) else 16,
        .SIZEOF_WCHAR_T = 4,
        .SIZEOF_PTHREAD_T = ptr_size,
        .SIZEOF_PTHREAD_KEY_T = if (is_macos) @as(i64, 8) else 4,
        .ALIGNOF_LONG = ptr_size,
        .ALIGNOF_SIZE_T = ptr_size,
        .ALIGNOF_MAX_ALIGN_T = if (host.result.cpu.arch == .aarch64 and is_macos) @as(i64, 8) else 16,

        .HAVE_BUILTIN_ATOMIC = 1,
        .HAVE_STD_ATOMIC = 1,
        .HAVE_GCC_UINT128_T = 1,
        .HAVE___UINT128_T = 1,
        .HAVE_LONG_DOUBLE = 1,
        .HAVE_CLOCK_T = 1,
        .HAVE_SSIZE_T = 1,
        .HAVE_SOCKLEN_T = 1,

        .HAVE_ALLOCA_H = 1,
        .HAVE_DIRENT_H = 1,
        .HAVE_DLFCN_H = 1,
        .HAVE_ENDIAN_H = if (is_linux) @as(?i64, 1) else null,
        .HAVE_ERRNO_H = 1,
        .HAVE_FCNTL_H = 1,
        .HAVE_INTTYPES_H = 1,
        .HAVE_LANGINFO_H = 1,
        .HAVE_POLL_H = 1,
        .HAVE_PTHREAD_H = 1,
        .HAVE_SCHED_H = 1,
        .HAVE_SETJMP_H = 1,
        .HAVE_SIGNAL_H = 1,
        .HAVE_STDINT_H = 1,
        .HAVE_STDIO_H = 1,
        .HAVE_STDLIB_H = 1,
        .HAVE_STRINGS_H = 1,
        .HAVE_STRING_H = 1,
        .HAVE_SYS_FILE_H = 1,
        .HAVE_SYS_IOCTL_H = 1,
        .HAVE_SYS_MMAN_H = 1,
        .HAVE_SYS_PARAM_H = 1,
        .HAVE_SYS_POLL_H = 1,
        .HAVE_SYS_RANDOM_H = if (is_linux or is_macos) @as(?i64, 1) else null,
        .HAVE_SYS_RESOURCE_H = 1,
        .HAVE_SYS_SELECT_H = 1,
        .HAVE_SYS_SOCKET_H = 1,
        .HAVE_SYS_STAT_H = 1,
        .HAVE_SYS_TIMES_H = 1,
        .HAVE_SYS_TIME_H = 1,
        .HAVE_SYS_TYPES_H = 1,
        .HAVE_SYS_UIO_H = 1,
        .HAVE_SYS_UTSNAME_H = 1,
        .HAVE_SYS_WAIT_H = 1,
        .HAVE_UNISTD_H = 1,
        .HAVE_UTIME_H = 1,
        .HAVE_WCHAR_H = 1,
        .SYS_SELECT_WITH_SYS_TIME = 1,

        .HAVE_DIRENT_D_TYPE = 1,
        .HAVE_STAT_TV_NSEC = if (is_linux) @as(?i64, 1) else null,
        .HAVE_STAT_TV_NSEC2 = if (is_macos) @as(?i64, 1) else null,
        .HAVE_STRUCT_STAT_ST_BLKSIZE = 1,
        .HAVE_STRUCT_STAT_ST_BLOCKS = 1,
        .HAVE_STRUCT_STAT_ST_RDEV = 1,
        .HAVE_STRUCT_TM_TM_ZONE = 1,
        .HAVE_TM_ZONE = 1,
        .HAVE_DECL_TZNAME = 1,
        .HAVE_TZNAME = 1,

        .HAVE_ACOSH = 1,
        .HAVE_ASINH = 1,
        .HAVE_ATANH = 1,
        .HAVE_ERF = 1,
        .HAVE_ERFC = 1,
        .HAVE_EXPM1 = 1,
        .HAVE_LOG1P = 1,
        .HAVE_LOG2 = 1,

        .HAVE_CLOCK = 1,
        .HAVE_CLOCK_GETRES = 1,
        .HAVE_CLOCK_GETTIME = 1,
        .HAVE_DIRFD = 1,
        .HAVE_DUP = 1,
        .HAVE_DUP2 = 1,
        .HAVE_FACCESSAT = 1,
        .HAVE_FCHDIR = 1,
        .HAVE_FCHMOD = 1,
        .HAVE_FDOPENDIR = 1,
        .HAVE_FSEEKO = 1,
        .HAVE_FSTATAT = 1,
        .HAVE_FSYNC = 1,
        .HAVE_FTELLO = 1,
        .HAVE_FTRUNCATE = 1,
        .HAVE_FUTIMENS = 1,
        .HAVE_GETC_UNLOCKED = 1,
        .HAVE_GETENTROPY = 1,
        .HAVE_GETPAGESIZE = 1,
        .HAVE_GETPID = 1,
        .HAVE_GETRANDOM = if (is_linux) @as(?i64, 1) else null,
        .HAVE_KILL = 1,
        .HAVE_LINK = 1,
        .HAVE_LINKAT = 1,
        .HAVE_LSTAT = 1,
        .HAVE_MBRTOWC = 1,
        .HAVE_MKDIRAT = 1,
        .HAVE_MKTIME = 1,
        .HAVE_MMAP = 1,
        .HAVE_NANOSLEEP = 1,
        .HAVE_OPENAT = 1,
        .HAVE_OPENDIR = 1,
        .HAVE_PATHCONF = 1,
        .HAVE_PIPE = 1,
        .HAVE_POLL = 1,
        .HAVE_PREAD = 1,
        .HAVE_PWRITE = 1,
        .HAVE_READLINK = 1,
        .HAVE_READLINKAT = 1,
        .HAVE_REALPATH = 1,
        .HAVE_RENAMEAT = 1,
        .HAVE_SETLOCALE = 1,
        .HAVE_SETVBUF = 1,
        .HAVE_SIGACTION = 1,
        .HAVE_SIGFILLSET = 1,
        .HAVE_SNPRINTF = 1,
        .HAVE_STRFTIME = 1,
        .HAVE_SYMLINK = 1,
        .HAVE_SYMLINKAT = 1,
        .HAVE_SYSCONF = 1,
        .HAVE_TIMEGM = 1,
        .HAVE_TIMES = 1,
        .HAVE_TMPFILE = 1,
        .HAVE_TRUNCATE = 1,
        .HAVE_UMASK = 1,
        .HAVE_UNAME = 1,
        .HAVE_UNLINKAT = 1,
        .HAVE_USABLE_WCHAR_T = 1,
        .HAVE_UTIMENSAT = 1,
        .HAVE_UTIMES = 1,
        .HAVE_WAITPID = 1,
        .HAVE_WCSCOLL = 1,
        .HAVE_WCSFTIME = 1,
        .HAVE_WCSXFRM = 1,
        .HAVE_WMEMCMP = 1,
        ._Py_HAVE_STRERROR_R = 1,
    });
    return ch;
}

/// Pre-populate every `#undef <NAME>` line in `pyconfig.h.in` as `.undef` so
/// Zig's strict `.autoconf_undef` ConfigHeader stays forward-compatible with
/// upstream `pyconfig.h.in` additions while explicit WASI/host overrides win.
fn defaultUndefAllFromPyconfigTemplate(ch: *std.Build.Step.ConfigHeader) void {
    const contents = @embedFile("pyconfig.h.in");
    var lines = std.mem.splitScalar(u8, contents, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (!std.mem.startsWith(u8, line, "#")) continue;
        const after_hash = std.mem.trimStart(u8, line[1..], " \t");
        if (!std.mem.startsWith(u8, after_hash, "undef")) continue;
        if (after_hash.len <= 5 or (after_hash[5] != ' ' and after_hash[5] != '\t')) continue;
        const rest = std.mem.trimStart(u8, after_hash[5..], " \t");
        var end: usize = 0;
        while (end < rest.len and (std.ascii.isAlphanumeric(rest[end]) or rest[end] == '_')) : (end += 1) {}
        if (end == 0) continue;
        const ident = rest[0..end];
        ch.addValue(ident, @TypeOf(null), null);
    }
}

const SysconfigOpts = struct {
    abiflags: []const u8,
    ldversion: []const u8,
    platform_name: []const u8,
    multiarch: []const u8,
    soabi: []const u8,
    alt_soabi: ?[]const u8,
    pydebug: bool,
    coop_threads: bool,
    is_wasm64: bool,
    host_triple: []const u8,
};

fn generateSysconfigDataPy(allocator: std.mem.Allocator, opts: SysconfigOpts) []const u8 {
    const py_debug_int: u8 = if (opts.pydebug) 1 else 0;
    const alt_soabi_str = opts.alt_soabi orelse "";
    const ptr_size: u8 = if (opts.is_wasm64) 8 else 4;
    const ext_suffix = std.fmt.allocPrint(allocator, ".{s}.so", .{opts.soabi}) catch @panic("OOM");
    const host_platform = std.fmt.allocPrint(allocator, "wasi-0.0.0-{s}", .{if (opts.is_wasm64) "wasm64" else "wasm32"}) catch @panic("OOM");
    const lib_name = std.fmt.allocPrint(allocator, "libpython{s}.a", .{opts.ldversion}) catch @panic("OOM");

    return std.fmt.allocPrint(allocator,
        \\# Auto-generated by build.zig for WASI cross-compilation.
        \\build_time_vars = {{
        \\ 'ABIFLAGS': '{s}',
        \\ 'ALT_SOABI': '{s}',
        \\ 'AR': 'zig ar',
        \\ 'BINDIR': '/bin',
        \\ 'BINLIBDEST': '/lib/python{s}',
        \\ 'CC': 'zig cc',
        \\ 'CFLAGS': '-std=c11 -fno-strict-aliasing -fwrapv -DPY_CALL_TRAMPOLINE',
        \\ 'CONFINCLUDEDIR': '/include',
        \\ 'CONFINCLUDEPY': '/include/python{s}',
        \\ 'DESTDIRS': '/ /lib /lib/python{s} /lib/python{s}/lib-dynload',
        \\ 'DESTLIB': '/lib/python{s}',
        \\ 'DYNLOADFILE': 'dynload_stub.o',
        \\ 'EXE': '.wasm',
        \\ 'EXT_SUFFIX': '{s}',
        \\ 'HAVE_DYNAMIC_LOADING': 0,
        \\ 'HAVE_PTHREAD_STUBS': {d},
        \\ 'HOST_GNU_TYPE': '{s}',
        \\ 'INCLUDEDIR': '/include',
        \\ 'INCLUDEPY': '/include/python{s}',
        \\ 'LDFLAGS': '',
        \\ 'LDLIBRARY': '{s}',
        \\ 'LDSHARED': 'zig cc',
        \\ 'LDVERSION': '{s}',
        \\ 'LIBDIR': '/lib',
        \\ 'LIBDEST': '/lib/python{s}',
        \\ 'LIBPC': '/lib/pkgconfig',
        \\ 'LIBPL': '/lib/python{s}/config-{s}-{s}',
        \\ 'LIBPYTHON': '',
        \\ 'LIBRARY': '{s}',
        \\ 'MACHDEP': '{s}',
        \\ 'MODULE_BUILDTYPE': 'static',
        \\ 'MULTIARCH': '{s}',
        \\ 'PLATLIBDIR': 'lib',
        \\ 'Py_DEBUG': {d},
        \\ 'Py_ENABLE_SHARED': 0,
        \\ 'Py_GIL_DISABLED': 0,
        \\ 'SHLIB_SUFFIX': '.so',
        \\ 'SIZEOF_VOID_P': {d},
        \\ 'SOABI': '{s}',
        \\ 'SOABI_PLATFORM': '{s}',
        \\ 'STATIC_LIBPYTHON': 1,
        \\ 'VERSION': '{s}',
        \\ 'WITH_DOC_STRINGS': 1,
        \\ 'WITH_PYMALLOC': 0,
        \\ '_PYTHON_HOST_PLATFORM': '{s}',
        \\ 'exec_prefix': '/',
        \\ 'installed_base': '/',
        \\ 'installed_platbase': '/',
        \\ 'prefix': '/',
        \\ 'py_version': '{s}',
        \\ 'py_version_nodot': '{s}',
        \\ 'py_version_short': '{s}',
        \\}}
        \\
    , .{
        opts.abiflags,
        alt_soabi_str,
        py_version,
        opts.ldversion,
        py_version,
        py_version,
        py_version,
        ext_suffix,
        @intFromBool(!opts.coop_threads),
        opts.host_triple,
        opts.ldversion,
        lib_name,
        opts.ldversion,
        py_version,
        py_version,
        opts.ldversion,
        opts.multiarch,
        lib_name,
        opts.platform_name,
        opts.multiarch,
        py_debug_int,
        ptr_size,
        opts.soabi,
        opts.multiarch,
        py_version,
        host_platform,
        py_version_full,
        py_version_nodot,
        py_version,
    }) catch @panic("OOM");
}

fn generateSysconfigVarsJson(allocator: std.mem.Allocator, opts: SysconfigOpts) []const u8 {
    const py_debug_int: u8 = if (opts.pydebug) 1 else 0;
    const alt_soabi_str = opts.alt_soabi orelse "";
    const ptr_size: u8 = if (opts.is_wasm64) 8 else 4;
    const ext_suffix = std.fmt.allocPrint(allocator, ".{s}.so", .{opts.soabi}) catch @panic("OOM");
    const host_platform = std.fmt.allocPrint(allocator, "wasi-0.0.0-{s}", .{if (opts.is_wasm64) "wasm64" else "wasm32"}) catch @panic("OOM");
    const lib_name = std.fmt.allocPrint(allocator, "libpython{s}.a", .{opts.ldversion}) catch @panic("OOM");

    return std.fmt.allocPrint(allocator,
        \\{{
        \\  "ABIFLAGS": "{s}",
        \\  "ALT_SOABI": "{s}",
        \\  "AR": "zig ar",
        \\  "BINDIR": "/bin",
        \\  "BINLIBDEST": "/lib/python{s}",
        \\  "CC": "zig cc",
        \\  "CFLAGS": "-std=c11 -fno-strict-aliasing -fwrapv -DPY_CALL_TRAMPOLINE",
        \\  "CONFINCLUDEDIR": "/include",
        \\  "CONFINCLUDEPY": "/include/python{s}",
        \\  "DESTDIRS": "/ /lib /lib/python{s} /lib/python{s}/lib-dynload",
        \\  "DESTLIB": "/lib/python{s}",
        \\  "DYNLOADFILE": "dynload_stub.o",
        \\  "EXE": ".wasm",
        \\  "EXT_SUFFIX": "{s}",
        \\  "HAVE_DYNAMIC_LOADING": 0,
        \\  "HAVE_PTHREAD_STUBS": {d},
        \\  "HOST_GNU_TYPE": "{s}",
        \\  "INCLUDEDIR": "/include",
        \\  "INCLUDEPY": "/include/python{s}",
        \\  "LDFLAGS": "",
        \\  "LDLIBRARY": "{s}",
        \\  "LDSHARED": "zig cc",
        \\  "LDVERSION": "{s}",
        \\  "LIBDIR": "/lib",
        \\  "LIBDEST": "/lib/python{s}",
        \\  "LIBPC": "/lib/pkgconfig",
        \\  "LIBPL": "/lib/python{s}/config-{s}-{s}",
        \\  "LIBPYTHON": "",
        \\  "LIBRARY": "{s}",
        \\  "MACHDEP": "{s}",
        \\  "MODULE_BUILDTYPE": "static",
        \\  "MULTIARCH": "{s}",
        \\  "PLATLIBDIR": "lib",
        \\  "Py_DEBUG": {d},
        \\  "Py_ENABLE_SHARED": 0,
        \\  "Py_GIL_DISABLED": 0,
        \\  "SHLIB_SUFFIX": ".so",
        \\  "SIZEOF_VOID_P": {d},
        \\  "SOABI": "{s}",
        \\  "SOABI_PLATFORM": "{s}",
        \\  "STATIC_LIBPYTHON": 1,
        \\  "VERSION": "{s}",
        \\  "WITH_DOC_STRINGS": 1,
        \\  "WITH_PYMALLOC": 0,
        \\  "_PYTHON_HOST_PLATFORM": "{s}",
        \\  "exec_prefix": "/",
        \\  "installed_base": "/",
        \\  "installed_platbase": "/",
        \\  "prefix": "/",
        \\  "py_version": "{s}",
        \\  "py_version_nodot": "{s}",
        \\  "py_version_short": "{s}"
        \\}}
        \\
    , .{
        opts.abiflags,
        alt_soabi_str,
        py_version,
        opts.ldversion,
        py_version,
        py_version,
        py_version,
        ext_suffix,
        @intFromBool(!opts.coop_threads),
        opts.host_triple,
        opts.ldversion,
        lib_name,
        opts.ldversion,
        py_version,
        py_version,
        opts.ldversion,
        opts.multiarch,
        lib_name,
        opts.platform_name,
        opts.multiarch,
        py_debug_int,
        ptr_size,
        opts.soabi,
        opts.multiarch,
        py_version,
        host_platform,
        py_version_full,
        py_version_nodot,
        py_version,
    }) catch @panic("OOM");
}

const BuildDetailsOpts = struct {
    abiflags: []const u8,
    ldversion: []const u8,
    platform_name: []const u8,
    multiarch: []const u8,
    is_wasm64: bool,
};

fn generateBuildDetailsJson(allocator: std.mem.Allocator, opts: BuildDetailsOpts) []const u8 {
    const abi_flags_json: []const u8 = if (opts.abiflags.len > 0) "[\"d\"]" else "[]";
    const arch_str: []const u8 = if (opts.is_wasm64) "wasm64" else "wasm32";
    return std.fmt.allocPrint(allocator,
        \\{{
        \\  "schema_version": "1.0",
        \\  "base_prefix": "/",
        \\  "base_interpreter": "/bin/python.wasm",
        \\  "platform": "wasi-0.0.0-{s}",
        \\  "language": {{
        \\    "version": "{s}",
        \\    "version_info": {{
        \\      "major": {d},
        \\      "minor": {d},
        \\      "micro": {d},
        \\      "releaselevel": "{s}",
        \\      "serial": {d}
        \\    }}
        \\  }},
        \\  "implementation": {{
        \\    "name": "cpython",
        \\    "cache_tag": "cpython-{s}",
        \\    "version": {{
        \\      "major": {d},
        \\      "minor": {d},
        \\      "micro": {d},
        \\      "releaselevel": "{s}",
        \\      "serial": {d}
        \\    }},
        \\    "hexversion": {d},
        \\    "_multiarch": "{s}",
        \\    "supports_isolated_interpreters": false
        \\  }},
        \\  "abi": {{
        \\    "flags": {s}
        \\  }},
        \\  "suffixes": {{
        \\    "source": [
        \\      ".py"
        \\    ],
        \\    "bytecode": [
        \\      ".pyc"
        \\    ],
        \\    "extensions": []
        \\  }},
        \\  "libpython": {{
        \\    "static": "/lib/libpython{s}.a"
        \\  }},
        \\  "c_api": {{
        \\    "headers": "/include/python{s}"
        \\  }}
        \\}}
        \\
    , .{
        arch_str,
        py_version,
        py_major,
        py_minor,
        py_micro,
        py_release_level,
        py_release_serial,
        py_version_nodot,
        py_major,
        py_minor,
        py_micro,
        py_release_level,
        py_release_serial,
        py_hexversion,
        opts.multiarch,
        abi_flags_json,
        opts.ldversion,
        opts.ldversion,
    }) catch @panic("OOM");
}
