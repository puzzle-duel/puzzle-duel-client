#!/usr/bin/env python3
"""Print staging App Distribution release notes with version identity."""
from __future__ import annotations

import argparse
import os
import subprocess
import sys


def git_value(args: list[str], fallback: str) -> str:
    try:
        return subprocess.check_output(["git", *args], text=True).strip() or fallback
    except (subprocess.CalledProcessError, FileNotFoundError):
        return fallback


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--sha", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--platform", default="staging")
    args = parser.parse_args(argv[1:])

    sha = args.sha or os.environ.get("GITHUB_SHA") or git_value(["rev-parse", "HEAD"], "unknown")
    branch = (
        args.branch
        or os.environ.get("GITHUB_REF_NAME")
        or git_value(["rev-parse", "--abbrev-ref", "HEAD"], "unknown")
    )
    print(
        "\n".join(
            [
                f"Puzzle Duel {args.platform}",
                f"version={args.version}",
                f"build={args.build}",
                f"sha={sha}",
                f"branch={branch}",
            ]
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
