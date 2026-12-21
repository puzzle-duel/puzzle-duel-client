#!/usr/bin/env python3
"""Print staging App Distribution release notes from the verified Git commit.

Identity fields stay version, build, SHA and branch. Tester-facing items come
from docs/releases/<version>.json at that commit. Distribution does not call
the live Jira API.
"""
from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import subprocess
import sys

REPO_ROOT = pathlib.Path(__file__).resolve().parents[3]
JIRA_ID_RE = re.compile(r"^PZD-[1-9][0-9]*$")
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
VERSION_RE = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
BUILD_RE = re.compile(r"^[1-9][0-9]*$")
BRANCH_RE = re.compile(r"^[A-Za-z0-9._/-]+$")
ALLOWED_SCOPES = {"client", "backend", "client+backend"}
ALLOWED_PLATFORMS = {"ios", "android"}
HEADER = "Puzzle Duel Staging"
SECTION = "Test Edilecek Yenilikler"


class ReleaseNotesError(SystemExit):
    """Fail-closed release notes error."""


def git_output(args: list[str], cwd: pathlib.Path | None = None) -> str:
    try:
        return subprocess.check_output(
            ["git", *args],
            cwd=str(cwd or REPO_ROOT),
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
    except (subprocess.CalledProcessError, FileNotFoundError) as error:
        raise ReleaseNotesError(f"git {' '.join(args)} failed") from error


def normalize_platform(raw: str) -> str:
    value = (raw or "").strip().lower()
    if value in {"ios", "iphone"}:
        return "ios"
    if value in {"android"}:
        return "android"
    if value in {"staging", "both", ""}:
        return "both"
    raise ReleaseNotesError(f"unsupported release notes platform: {raw}")


def validate_identity(version: str, build: str, sha: str, branch: str) -> None:
    if not VERSION_RE.fullmatch(version):
        raise ReleaseNotesError(f"invalid marketing version: {version}")
    if not BUILD_RE.fullmatch(str(build)):
        raise ReleaseNotesError(f"invalid build number: {build}")
    if not SHA_RE.fullmatch(sha):
        raise ReleaseNotesError(f"invalid commit SHA: {sha}")
    if not branch or branch in {"HEAD", "unknown"} or not BRANCH_RE.fullmatch(branch):
        raise ReleaseNotesError(f"invalid build branch: {branch}")


def resolve_sha(explicit: str, repo: pathlib.Path) -> str:
    sha = (explicit or os.environ.get("GITHUB_SHA") or git_output(["rev-parse", "HEAD"], repo)).strip()
    if not SHA_RE.fullmatch(sha):
        raise ReleaseNotesError(f"invalid commit SHA: {sha}")
    resolved = git_output(["rev-parse", "--verify", f"{sha}^{{commit}}"], repo)
    if resolved != sha and not resolved.startswith(sha):
        # rev-parse returns the full SHA; require the caller SHA to match it.
        if explicit and explicit != resolved:
            raise ReleaseNotesError(f"commit SHA does not resolve: {sha}")
    return resolved


def resolve_branch(explicit: str, repo: pathlib.Path) -> str:
    branch = (
        explicit
        or os.environ.get("GITHUB_REF_NAME")
        or git_output(["rev-parse", "--abbrev-ref", "HEAD"], repo)
    ).strip()
    if branch == "HEAD":
        branch = (os.environ.get("GITHUB_HEAD_REF") or "").strip()
    return branch


def manifest_relpath(version: str) -> str:
    return f"docs/releases/{version}.json"


def load_manifest_from_commit(version: str, sha: str, repo: pathlib.Path) -> dict:
    relpath = manifest_relpath(version)
    try:
        raw = subprocess.check_output(
            ["git", "show", f"{sha}:{relpath}"],
            cwd=str(repo),
            text=True,
            stderr=subprocess.DEVNULL,
        )
    except (subprocess.CalledProcessError, FileNotFoundError) as error:
        raise ReleaseNotesError(
            f"release manifest missing from commit {sha}: {relpath}"
        ) from error
    return parse_manifest(raw, version)


def load_manifest_file(path: pathlib.Path, version: str) -> dict:
    if not path.is_file():
        raise ReleaseNotesError(f"release manifest missing: {path}")
    return parse_manifest(path.read_text(encoding="utf-8"), version)


def parse_manifest(raw: str, expected_version: str) -> dict:
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as error:
        raise ReleaseNotesError("release manifest is not valid JSON") from error
    if not isinstance(payload, dict):
        raise ReleaseNotesError("release manifest must be a JSON object")
    version = str(payload.get("version") or "").strip()
    if version != expected_version:
        raise ReleaseNotesError(
            f"release manifest version {version!r} does not match {expected_version}"
        )
    items = payload.get("items")
    if items is None:
        raise ReleaseNotesError("release manifest items are missing")
    if not isinstance(items, list):
        raise ReleaseNotesError("release manifest items must be a list")
    seen: set[str] = set()
    normalized: list[dict] = []
    for index, item in enumerate(items):
        if not isinstance(item, dict):
            raise ReleaseNotesError(f"release manifest item {index} is invalid")
        jira_id = str(item.get("jiraId") or "").strip()
        if not JIRA_ID_RE.fullmatch(jira_id):
            raise ReleaseNotesError(f"invalid Jira ID: {jira_id or '<empty>'}")
        if jira_id in seen:
            raise ReleaseNotesError(f"duplicate Jira ID: {jira_id}")
        seen.add(jira_id)
        title = str(item.get("titleTr") or "").strip()
        tester = str(item.get("testerCheckTr") or "").strip()
        if not title or not tester:
            raise ReleaseNotesError(f"{jira_id} is missing Turkish tester text")
        scope = str(item.get("scope") or "").strip()
        if scope not in ALLOWED_SCOPES:
            raise ReleaseNotesError(f"{jira_id} has invalid scope: {scope}")
        platforms = item.get("platforms")
        if not isinstance(platforms, list) or not platforms:
            raise ReleaseNotesError(f"{jira_id} is missing platforms")
        platform_set = []
        for platform in platforms:
            value = str(platform).strip().lower()
            if value not in ALLOWED_PLATFORMS:
                raise ReleaseNotesError(f"{jira_id} has invalid platform: {platform}")
            if value not in platform_set:
                platform_set.append(value)
        included = item.get("included")
        if included not in {True, False}:
            raise ReleaseNotesError(f"{jira_id} included must be true or false")
        backend_ready = item.get("backendStagingReady")
        if backend_ready not in {True, False}:
            raise ReleaseNotesError(f"{jira_id} backendStagingReady must be true or false")
        commit = str(item.get("commit") or "").strip()
        if commit and not SHA_RE.fullmatch(commit):
            raise ReleaseNotesError(f"{jira_id} commit must be a 40-character SHA")
        normalized.append(
            {
                "jiraId": jira_id,
                "titleTr": title,
                "testerCheckTr": tester,
                "scope": scope,
                "platforms": platform_set,
                "included": included,
                "backendStagingReady": backend_ready,
                "commit": commit,
            }
        )
    payload["items"] = normalized
    payload["version"] = version
    return payload


def item_visible(item: dict, platform: str) -> bool:
    if not item["included"]:
        return False
    if item["scope"] in {"backend", "client+backend"} and not item["backendStagingReady"]:
        return False
    if platform == "both":
        return True
    return platform in item["platforms"]


def format_item(item: dict) -> str:
    return f"{item['jiraId']} — {item['titleTr']}. {item['testerCheckTr']}"


def render_notes(
    *,
    version: str,
    build: str,
    sha: str,
    branch: str,
    platform: str,
    manifest: dict,
) -> str:
    validate_identity(version, build, sha, branch)
    lines = [
        HEADER,
        f"version={version}",
        f"build={build}",
        f"sha={sha}",
        f"branch={branch}",
        "",
        SECTION,
    ]
    for item in manifest["items"]:
        if item_visible(item, platform):
            lines.append(format_item(item))
    return "\n".join(lines) + "\n"


def read_pubspec_version(repo: pathlib.Path) -> str:
    pubspec = repo / "apps/mobile/pubspec.yaml"
    for line in pubspec.read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            value = line.split(":", 1)[1].strip()
            return value.split("+", 1)[0]
    raise ReleaseNotesError("pubspec marketing version missing")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--sha", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--platform", default="staging")
    parser.add_argument("--manifest", default="")
    parser.add_argument("--repo", default=str(REPO_ROOT))
    args = parser.parse_args(argv[1:])

    repo = pathlib.Path(args.repo).resolve()
    version = args.version.strip()
    build = str(args.build).strip()
    platform = normalize_platform(args.platform)
    sha = resolve_sha(args.sha.strip(), repo)
    branch = resolve_branch(args.branch.strip(), repo)
    validate_identity(version, build, sha, branch)

    pubspec_version = read_pubspec_version(repo)
    if version != pubspec_version:
        raise ReleaseNotesError(
            f"requested version {version} does not match pubspec {pubspec_version}"
        )

    if args.manifest:
        manifest = load_manifest_file(pathlib.Path(args.manifest), version)
    else:
        manifest = load_manifest_from_commit(version, sha, repo)

    sys.stdout.write(
        render_notes(
            version=version,
            build=build,
            sha=sha,
            branch=branch,
            platform=platform,
            manifest=manifest,
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
