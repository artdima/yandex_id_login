#!/usr/bin/env python3
"""Registers a Swift file from example/ios/RunnerTests in the Xcode project.

The example project lists test sources explicitly, so a new test file is not
compiled until project.pbxproj references it. Usage:

    tool/add_ios_test.py SomeTests.swift
"""
import hashlib
import pathlib
import sys

ANCHOR_FILE = "331C807B294A618700263BE5 /* RunnerTests.swift */"
ANCHOR_BUILD = "331C808B294A63AB00263BE5 /* RunnerTests.swift in Sources */"


def main() -> int:
    if len(sys.argv) != 2 or not sys.argv[1].endswith(".swift"):
        print(__doc__)
        return 64
    name = sys.argv[1]
    root = pathlib.Path(__file__).resolve().parent.parent
    if not (root / "example/ios/RunnerTests" / name).is_file():
        print(f"example/ios/RunnerTests/{name} does not exist")
        return 1
    project = root / "example/ios/Runner.xcodeproj/project.pbxproj"
    text = project.read_text()
    if f"/* {name} */" in text:
        print(f"{name} is already registered")
        return 0

    digest = hashlib.md5(name.encode()).hexdigest().upper()
    file_id, build_id = digest[:24], digest[8:32]
    file_ref = f"{file_id} /* {name} */"
    build_ref = f"{build_id} /* {name} in Sources */"

    out, inserted = [], 0
    for line in text.splitlines(keepends=True):
        out.append(line)
        indent = line[: len(line) - len(line.lstrip("\t"))]
        stripped = line.strip()
        if stripped.startswith(f"{ANCHOR_BUILD} = {{isa = PBXBuildFile;"):
            out.append(f"{indent}{build_ref} = {{isa = PBXBuildFile; fileRef = {file_ref}; }};\n")
            inserted += 1
        elif stripped.startswith(f"{ANCHOR_FILE} = {{isa = PBXFileReference;"):
            out.append(
                f"{indent}{file_ref} = {{isa = PBXFileReference; lastKnownFileType = "
                f'sourcecode.swift; path = {name}; sourceTree = "<group>"; }};\n'
            )
            inserted += 1
        elif stripped == f"{ANCHOR_FILE},":
            out.append(f"{indent}{file_ref},\n")
            inserted += 1
        elif stripped == f"{ANCHOR_BUILD},":
            out.append(f"{indent}{build_ref},\n")
            inserted += 1
    if inserted != 4:
        print(f"expected 4 insertion points, found {inserted}; project left unchanged")
        return 1
    project.write_text("".join(out))
    print(f"registered {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
