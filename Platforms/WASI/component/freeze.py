"""Freeze an app and every module that it can import.

The build runs this with the WASI Python from the same checkout, so that the
bytecode matches the interpreter in the component. It needs
-X frozen_modules=off, to read the standard library from its source.
"""

import _imp
import argparse
import importlib.util
import marshal
import os
import pkgutil
import sys
import types
from modulefinder import ModuleFinder

STDLIB = "/Lib"

# Modules that C code imports by name, which reading Python code cannot find.
IMPORTED_BY_C = [
    "_py_warnings",
    "_pydecimal",
    "_pylong",
    "_strptime",
    "ast",
    "asyncio",
    "codecs",
    "collections",
    "copy",
    "copyreg",
    "csv",
    "encodings.*",
    "functools",
    "importlib",
    "io",
    "json",
    "numbers",
    "pickle",
    "re",
    "string.templatelib",
    "struct",
    "traceback",
    "types",
    "typing",
    "warnings",
    "weakref",
    "xml.etree.ElementPath",
    "zoneinfo._common",
    "zoneinfo._tzpath",
]


def frozen_in_libpython():
    _imp._override_frozen_modules_for_tests(1)
    try:
        return set(_imp._frozen_module_names())
    finally:
        _imp._override_frozen_modules_for_tests(-1)


def expand(name, path):
    """Yield the modules that an --include argument names."""
    package, star, _ = name.partition(".*")
    yield package
    if star:
        spec = importlib.util.find_spec(package)
        if spec is None or spec.submodule_search_locations is None:
            sys.exit(f"cannot include {name}: {package} is not a package")
        for info in pkgutil.walk_packages(
            spec.submodule_search_locations, package + "."
        ):
            if not info.name.endswith(".__main__"):
                yield info.name


def rename(code, filename):
    """Change the file name, which tracebacks and warnings try to read.

    That stops a component in a WIT function that is not async.
    """
    return code.replace(
        co_filename=filename,
        co_consts=tuple(
            rename(const, filename)
            if isinstance(const, types.CodeType)
            else const
            for const in code.co_consts
        ),
    )


def report_missing(finder, built_in):
    """Warn about imports in the app that will fail in the component."""
    # The standard library has names such as os.path that are not files.
    known = sys.stdlib_module_names | built_in
    missing, maybe = finder.any_missing_maybe()
    for name in sorted({*missing, *maybe}):
        importers = [
            importer
            for importer in finder.badmodules.get(name, ())
            if (module := finder.modules.get(importer))
            and module.__file__
            and not module.__file__.startswith(STDLIB + "/")
        ]
        if importers and name.partition(".")[0] not in known:
            print(
                f"warning: {', '.join(sorted(importers))} imports {name}, "
                "which was not found",
                file=sys.stderr,
            )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("app")
    parser.add_argument(
        "--main",
        action="store_true",
        help="run the app as __main__ instead of importing it",
    )
    parser.add_argument("--path", action="append", default=[])
    parser.add_argument("--include", action="append", default=[])
    parser.add_argument("--extension", action="append", default=[])
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    app_dir, app_file = os.path.split(args.app)
    app_name = app_file.removesuffix(".py")
    if not args.main and app_name in sys.stdlib_module_names:
        sys.exit(
            f"error: rename {app_file}, because Python has a module "
            f"named {app_name}"
        )
    path = [app_dir, *args.path, STDLIB]
    sys.path[:] = path
    finder = ModuleFinder(
        path,
        excludes=["test"],
    )
    if args.main:
        finder.run_script(args.app)
    else:
        finder.import_hook(app_name)
    for include in IMPORTED_BY_C + args.include:
        for name in expand(include, path):
            finder.import_hook(name)
    report_missing(finder, {"_wit_component", *args.extension})

    modules = {
        name: module.__code__
        for name, module in finder.modules.items()
        if module.__code__
    }
    # Packages without an __init__.py have no code.
    for name in list(modules):
        while name := name.rpartition(".")[0]:
            if name not in modules:
                modules[name] = compile("", "", "exec")

    skip = frozen_in_libpython()
    data = bytearray()
    entries = []
    for name, code in sorted(modules.items()):
        if name in skip:
            continue
        is_package = any(other.startswith(name + ".") for other in modules)
        module = finder.modules.get(name)
        is_package |= module is not None and module.__path__ is not None
        code = marshal.dumps(rename(code, f"<frozen {name}>"))
        entries.append(
            f'    {{"{name}", data + {len(data)}, {len(code)}, '
            f"{int(is_package)}}},\n"
        )
        data += code

    with open(f"{args.out}/frozen_app.bin", "wb") as file:
        file.write(data)
    with open(f"{args.out}/frozen_app.c", "w", encoding="utf-8") as file:
        file.write(
            '#include "Python.h"\n\n'
            "static const unsigned char data[] = {\n"
            '#embed "frozen_app.bin"\n'
            "};\n\n"
            "const struct _frozen component_frozen_modules[] = {\n"
        )
        file.writelines(entries)
        file.write("    {0}\n};\n")


if __name__ == "__main__":
    main()
