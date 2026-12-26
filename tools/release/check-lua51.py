"""Run addon checks with Lupa's Lua 5.1 runtime (optional test dependency)."""

import argparse
import sys
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--module-path", type=Path)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--syntax", nargs="*", type=Path, default=[])
    parser.add_argument("--tests", nargs="*", type=Path, default=[])
    args = parser.parse_args()

    if args.module_path:
        sys.path.insert(0, str(args.module_path.resolve(strict=True)))
    from lupa.lua51 import LuaRuntime

    runtime = LuaRuntime()
    assert runtime.eval("_VERSION") == "Lua 5.1"
    check = runtime.eval("function(source, name) assert(loadstring(source, name)) end")
    if args.package:
        args.syntax.extend(sorted(args.package.rglob("*.lua")))
    for file in args.syntax:
        check(file.read_bytes().removeprefix(b"\xef\xbb\xbf"), ("@" + file.as_posix()).encode("utf-8"))
    for test in args.tests:
        # Match separate Lua CLI invocations: fixtures must not share globals.
        runtime = LuaRuntime()
        runtime.globals().arg = runtime.table_from(
            {0: test.as_posix(), 1: args.root.resolve().as_posix()}
        )
        try:
            runtime.execute(test.read_bytes(), name="@" + test.as_posix())
        except Exception as exc:
            raise RuntimeError(f"Lua 5.1 regression failed: {test}") from exc
    print(f"Lua 5.1: {len(args.syntax)} syntax checks and {len(args.tests)} regressions passed.")


if __name__ == "__main__":
    main()
