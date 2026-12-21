#!/usr/bin/env python3
"""Add or replace one Jira item in the current marketing-version release manifest.

This is a local repository edit. It does not call Jira and does not distribute
a Firebase package.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent
REPO = ROOT.parents[2]
sys.path.insert(0, str(ROOT))

import pzd_pubspec_marketing_version as marketing  # noqa: E402
import pzd_staging_release_notes as notes  # noqa: E402


def manifest_path(version: str) -> pathlib.Path:
    return REPO / "docs" / "releases" / f"{version}.json"


def load_or_create(version: str) -> dict:
    path = manifest_path(version)
    if not path.exists():
        previous = ""
        return {
            "schemaVersion": 1,
            "version": version,
            "previousVersion": previous,
            "previousReleaseCommit": "",
            "items": [],
        }
    return notes.parse_manifest(path.read_text(encoding="utf-8"), version)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jira", required=True)
    parser.add_argument("--title-tr", required=True)
    parser.add_argument("--tester-check-tr", required=True)
    parser.add_argument("--scope", default="client", choices=sorted(notes.ALLOWED_SCOPES))
    parser.add_argument("--platforms", default="ios,android")
    parser.add_argument("--included", action="store_true")
    parser.add_argument("--backend-staging-ready", action="store_true")
    parser.add_argument("--backend-staging-commit", default="")
    parser.add_argument("--backend-staging-evidence", default="")
    parser.add_argument("--relist-reason", default="")
    parser.add_argument("--commit", default="")
    parser.add_argument("--replace", action="store_true")
    args = parser.parse_args(argv[1:])

    version, _fallback = marketing.read_pubspec_version()
    payload = load_or_create(version)
    platforms = [part.strip().lower() for part in args.platforms.split(",") if part.strip()]
    item = {
        "jiraId": args.jira.strip(),
        "titleTr": args.title_tr.strip(),
        "testerCheckTr": args.tester_check_tr.strip(),
        "scope": args.scope,
        "platforms": platforms,
        "included": bool(args.included),
        "backendStagingReady": bool(args.backend_staging_ready) or args.scope == "client",
        "commit": args.commit.strip(),
        "backendStagingCommit": args.backend_staging_commit.strip(),
        "backendStagingEvidence": args.backend_staging_evidence.strip(),
        "relistReason": args.relist_reason.strip(),
    }
    if item["included"] and not item["commit"]:
        raise SystemExit("included items require --commit")
    existing = [entry["jiraId"] for entry in payload["items"]]
    if item["jiraId"] in existing and not args.replace:
        raise SystemExit(f"duplicate Jira ID: {item['jiraId']}")
    payload["items"] = [entry for entry in payload["items"] if entry["jiraId"] != item["jiraId"]]
    payload["items"].append(item)
    notes.parse_manifest(json.dumps(payload, ensure_ascii=False), version)
    path = manifest_path(version)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
