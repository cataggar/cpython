#!/usr/bin/env python3
"""Package CPython WASI 0.3 artifacts into .tar.zst and .tar.zst.ghr."""

from __future__ import annotations

import argparse
import json
import os
import shutil
import stat
import subprocess
import tarfile
import tempfile
from pathlib import Path

WASM_MAGIC = b"\x00asm"

EXCLUDED_DIR_NAMES = frozenset({"__pycache__"})
EXCLUDED_SUFFIXES = (".pyc", ".pyo", ".ghr", ".minisig", ".sigstore.json")


def validate_package_name(name: str) -> None:
    if (
        not name
        or name in {".", ".."}
        or "/" in name
        or "\\" in name
        or ".." in name
        or name.endswith(".wasm")
    ):
        raise ValueError(
            f"Invalid --name {name!r}: expected a bare stem without path "
            "separators or '.wasm' suffix"
        )


def render_ghr_manifest(*, py_version: str, target_arch: str) -> str:
    """Render a cataggar/ghr v1 ZON sidecar manifest for Wasmtime."""
    args: list[str] = ["run"]
    if target_arch == "wasm64":
        args.extend(["-W", "component-model-memory64=y"])
    args.extend([
        "-W",
        "component-model-async=y",
        "-W",
        "component-model-async-stackful=y",
        "-W",
        "component-model-more-async-builtins=y",
        "-W",
        "component-model-error-context=y",
        "-W",
        "component-model-threading=y",
        "-W",
        "max-wasm-stack=33554432",
        "-W",
        "async-stack-size=67108864",
        "-S",
        "p3=y",
        "-S",
        "cli-exit-with-code=y",
        "-S",
        "inherit-env=y",
        f"--dir=${{GHR_TOOL_DIR}}/Lib::/lib/python{py_version}",
        "--dir=.",
    ])

    lines = [
        ".{",
        "    .version = 1,",
        '    .runtime = "wasmtime",',
        "    .runtimeArgs = .{",
    ]
    i = 0
    while i < len(args):
        if i + 1 < len(args) and args[i] in ("-W", "-S"):
            lines.append(f'        "{args[i]}", "{args[i + 1]}",')
            i += 2
        else:
            lines.append(f'        "{args[i]}",')
            i += 1
    lines.extend([
        "    },",
        "}",
        "",
    ])
    return "\n".join(lines)


def validate_wasm(wasm_path: Path) -> None:
    if not wasm_path.is_file():
        raise FileNotFoundError(f"Missing Wasm binary: {wasm_path}")
    with wasm_path.open("rb") as f:
        magic = f.read(4)
    if magic != WASM_MAGIC:
        raise ValueError(
            f"Invalid WebAssembly magic bytes in {wasm_path}: {magic!r}"
        )


def copy_tree_filtered(src_dir: Path, dst_dir: Path) -> None:
    if not src_dir.is_dir():
        raise FileNotFoundError(f"Missing source directory: {src_dir}")
    for root, dirs, files in os.walk(src_dir):
        root_path = Path(root)
        dirs[:] = sorted(d for d in dirs if d not in EXCLUDED_DIR_NAMES)
        rel_root = root_path.relative_to(src_dir)
        out_root = dst_dir / rel_root
        out_root.mkdir(parents=True, exist_ok=True)
        for filename in sorted(files):
            if filename.endswith(EXCLUDED_SUFFIXES):
                continue
            src_file = root_path / filename
            if src_file.is_file():
                shutil.copy2(src_file, out_root / filename)


def write_package_build_details(
    src_path: Path, dst_path: Path, *, wasm_member: str
) -> None:
    """Write PEP 739 build-details.json with paths relative to the bundle."""
    details = json.loads(src_path.read_text(encoding="utf-8"))
    # build-details.json sits in Lib/, one level below the bundle root.
    details["base_prefix"] = ".."
    details["base_interpreter"] = wasm_member
    details.setdefault("libpython", {})["static"] = "libpython.a"
    details.setdefault("c_api", {})["headers"] = "Include"
    dst_path.write_text(json.dumps(details, indent=2) + "\n", encoding="utf-8")


def _normalize_tarinfo(info: tarfile.TarInfo) -> tarfile.TarInfo:
    info.uid = 0
    info.gid = 0
    info.uname = ""
    info.gname = ""
    info.mtime = 0
    if info.isdir():
        info.mode = 0o755
    elif info.mode & stat.S_IXUSR:
        info.mode = 0o755
    else:
        info.mode = 0o644
    return info


def _iter_sorted_paths(root: Path, top_names: list[str]) -> list[Path]:
    collected: list[Path] = []
    for name in sorted(top_names):
        top = root / name
        collected.append(top)
        if top.is_dir():
            for cur_root, dirs, files in os.walk(top):
                dirs.sort()
                files.sort()
                cur = Path(cur_root)
                for d in dirs:
                    collected.append(cur / d)
                for f in files:
                    collected.append(cur / f)
    return collected


def create_deterministic_tar_zst(
    staging_root: Path, members: list[str], archive_path: Path
) -> None:
    """Create a deterministic .tar.zst using stdlib tarfile + zstd."""
    archive_path.parent.mkdir(parents=True, exist_ok=True)
    # Window log <= 23 (<= 8 MiB) matches ghr's embedded zstd decoder limit.
    zstd_cmd = [
        "zstd",
        "-q",
        "-19",
        "--zstd=wlog=23",
        "-T0",
        "-f",
        "-o",
        str(archive_path),
    ]
    paths = _iter_sorted_paths(staging_root, members)
    with subprocess.Popen(zstd_cmd, stdin=subprocess.PIPE) as zstd_proc:
        assert zstd_proc.stdin is not None
        try:
            with tarfile.open(
                fileobj=zstd_proc.stdin,
                mode="w|",
                format=tarfile.PAX_FORMAT,
            ) as tf:
                for path in paths:
                    arcname = path.relative_to(staging_root).as_posix()
                    info = tf.gettarinfo(path, arcname=arcname)
                    info = _normalize_tarinfo(info)
                    if info.isreg():
                        with path.open("rb") as f:
                            tf.addfile(info, f)
                    else:
                        tf.addfile(info)
        finally:
            zstd_proc.stdin.close()
        rc = zstd_proc.wait()
    if rc != 0:
        raise RuntimeError(f"zstd exited with status {rc}")


def verify_bundle(
    archive_path: Path,
    sidecar_path: Path,
    *,
    name: str,
    sysconfig_py_name: str,
    sysconfig_json_name: str,
    py_version: str,
) -> None:
    subprocess.run(["zstd", "-t", "-q", str(archive_path)], check=True)
    entries: set[str] = set()
    with subprocess.Popen(
        ["zstd", "-dc", str(archive_path)], stdout=subprocess.PIPE
    ) as zstd_proc:
        assert zstd_proc.stdout is not None
        try:
            with tarfile.open(fileobj=zstd_proc.stdout, mode="r|") as tf:
                for member in tf:
                    entries.add(member.name.lstrip("./").rstrip("/"))
        finally:
            zstd_proc.stdout.close()
        rc = zstd_proc.wait()
    if rc != 0:
        raise RuntimeError("zstd decompression failed during verification")

    required = {
        f"{name}.wasm",
        "Lib/os.py",
        f"Lib/{sysconfig_py_name}",
        f"Lib/{sysconfig_json_name}",
        "Lib/build-details.json",
        "Lib/lib-dynload",
        "Include/Python.h",
        "Include/pyconfig.h",
        "libpython.a",
        "LICENSE",
        "wasmtime.toml",
    }
    missing = sorted(required - entries)
    if missing:
        raise ValueError(
            f"Archive {archive_path} is missing required members: {missing}"
        )

    for entry in entries:
        if "/__pycache__/" in f"/{entry}/" or entry.endswith(
            EXCLUDED_SUFFIXES
        ):
            raise ValueError(
                f"Archive {archive_path} contains forbidden entry: {entry}"
            )

    sidecar_text = sidecar_path.read_text(encoding="utf-8")
    expected_mount = f'"--dir=${{GHR_TOOL_DIR}}/Lib::/lib/python{py_version}"'
    if expected_mount not in sidecar_text:
        raise ValueError(f"Sidecar {sidecar_path} is missing {expected_mount}")
    if '"--dir=."' not in sidecar_text:
        raise ValueError(f"Sidecar {sidecar_path} is missing --dir=.")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--name",
        default="python",
        help="Bundle and root .wasm stem (default: python)",
    )
    parser.add_argument("--wasm", required=True, type=Path)
    parser.add_argument("--libpython", required=True, type=Path)
    parser.add_argument("--pyconfig", required=True, type=Path)
    parser.add_argument("--sysconfig-py", required=True, type=Path)
    parser.add_argument("--sysconfig-json", required=True, type=Path)
    parser.add_argument("--build-details", required=True, type=Path)
    parser.add_argument("--lib-dir", required=True, type=Path)
    parser.add_argument("--include-dir", required=True, type=Path)
    parser.add_argument("--license", required=True, type=Path)
    parser.add_argument("--wasmtime-toml", required=True, type=Path)
    parser.add_argument("--py-version", required=True)
    parser.add_argument(
        "--target-arch", required=True, choices=("wasm32", "wasm64")
    )
    parser.add_argument("--out-archive", required=True, type=Path)
    parser.add_argument("--out-sidecar", required=True, type=Path)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> None:
    args = parse_args(argv)
    validate_package_name(args.name)
    validate_wasm(args.wasm)

    args.out_archive.parent.mkdir(parents=True, exist_ok=True)
    args.out_sidecar.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(
        prefix=f"cpython-wasi-pkg-{args.name}-"
    ) as tmp:
        stage = Path(tmp)
        wasm_member = f"{args.name}.wasm"
        shutil.copy2(args.wasm, stage / wasm_member)
        shutil.copy2(args.libpython, stage / "libpython.a")
        shutil.copy2(args.license, stage / "LICENSE")
        shutil.copy2(args.wasmtime_toml, stage / "wasmtime.toml")

        stage_lib = stage / "Lib"
        copy_tree_filtered(args.lib_dir, stage_lib)
        shutil.copy2(args.sysconfig_py, stage_lib / args.sysconfig_py.name)
        shutil.copy2(args.sysconfig_json, stage_lib / args.sysconfig_json.name)
        write_package_build_details(
            args.build_details,
            stage_lib / "build-details.json",
            wasm_member=wasm_member,
        )
        (stage_lib / "lib-dynload").mkdir(parents=True, exist_ok=True)

        stage_inc = stage / "Include"
        copy_tree_filtered(args.include_dir, stage_inc)
        shutil.copy2(args.pyconfig, stage_inc / "pyconfig.h")

        members = [
            wasm_member,
            "Lib",
            "Include",
            "libpython.a",
            "LICENSE",
            "wasmtime.toml",
        ]
        create_deterministic_tar_zst(stage, members, args.out_archive)
        sidecar = render_ghr_manifest(
            py_version=args.py_version, target_arch=args.target_arch
        )
        args.out_sidecar.write_text(sidecar, encoding="utf-8")

    verify_bundle(
        args.out_archive,
        args.out_sidecar,
        name=args.name,
        sysconfig_py_name=args.sysconfig_py.name,
        sysconfig_json_name=args.sysconfig_json.name,
        py_version=args.py_version,
    )


if __name__ == "__main__":
    main()
