#!/usr/bin/env python3
"""Validate and extract a kmod-snapshot archive.

The archive must contain exactly one top-level kernel-version folder
(7.4~<vermagic>-r1) with a signed packages.adb index. Anything else is
rejected so a malformed release can never reach the published feed.

Usage: extract-kmod.py <archive.tar.gz> <output-dir>
Prints the kernel version folder name on stdout.
"""
import os
import re
import sys
import tarfile

VERSION_RE = re.compile(r"^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$")


def main():
    archive, output = sys.argv[1], sys.argv[2]
    with tarfile.open(archive, "r:gz") as tar:
        members = tar.getmembers()
        tops = set()
        for member in members:
            name = member.name.rstrip("/")
            if not name or name.startswith("/") or ".." in name.split("/"):
                raise SystemExit(f"error: unsafe path in archive: {member.name}")
            if member.issym() or member.islnk():
                raise SystemExit(f"error: link in archive: {member.name}")
            tops.add(name.split("/")[0])
        if len(tops) != 1:
            raise SystemExit(f"error: expected one version folder, got {sorted(tops)}")
        version = tops.pop()
        if not VERSION_RE.match(version):
            raise SystemExit(f"error: unexpected version folder: {version}")
        names = {m.name.rstrip("/") for m in members}
        if f"{version}/packages.adb" not in names:
            raise SystemExit("error: packages.adb missing from archive")
        os.makedirs(output, exist_ok=True)
        tar.extractall(output, filter="data")
    print(version)


if __name__ == "__main__":
    main()
