#!/usr/bin/env python3
"""Print the marketing version from apps/mobile/pubspec.yaml.

pubspec.yaml is the single source of truth for the marketing version.
The optional +build suffix is a local fallback only and is never used as
the signed staging distribution build number.
"""
from __future__ import annotations

import pathlib
import re
import sys

PUBSPEC = pathlib.Path(__file__).resolve().parents[1] / "pubspec.yaml"
VERSION_RE = re.compile(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?\s*$")


def read_pubspec_version(path: pathlib.Path = PUBSPEC) -> tuple[str, str]:
    for line in path.read_text(encoding="utf-8").splitlines():
        match = VERSION_RE.match(line)
        if match:
            return match.group(1), match.group(2) or "1"
    raise SystemExit(f"pubspec marketing version missing or invalid: {path}")


def main(argv: list[str]) -> int:
    marketing, fallback_build = read_pubspec_version()
    if argv[1:] == ["--fallback-build"]:
        print(fallback_build)
        return 0
    if argv[1:] == ["--full"]:
        print(f"{marketing}+{fallback_build}")
        return 0
    print(marketing)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
