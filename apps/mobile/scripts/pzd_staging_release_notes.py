#!/usr/bin/env python3
"""Print staging App Distribution release notes from the verified Git commit.

Identity fields stay version, build, SHA and branch. Tester-facing items come
from docs/releases/<version>.json at that commit. Included Jira items must be
proven by commit ancestry against the previous-release baseline. Distribution
does not call the live Jira API.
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
VERSION_BRANCH_RE = re.compile(r"^version/[0-9]+\.[0-9]+\.[0-9]+$")
ALLOWED_SCOPES = {"client", "backend", "client+backend"}
ALLOWED_PLATFORMS = {"ios", "android"}
ALLOWED_MODES = {"preview", "distribute"}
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


def git_ok(args: list[str], cwd: pathlib.Path) -> bool:
    result = subprocess.run(
        ["git", *args],
        cwd=str(cwd),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    return result.returncode == 0


def commit_exists(sha: str, repo: pathlib.Path) -> bool:
    return git_ok(["rev-parse", "--verify", f"{sha}^{{commit}}"], repo)


def is_ancestor(ancestor: str, descendant: str, repo: pathlib.Path) -> bool:
    if not commit_exists(ancestor, repo) or not commit_exists(descendant, repo):
        return False
    return git_ok(["merge-base", "--is-ancestor", ancestor, descendant], repo)


def normalize_platform(raw: str) -> str:
    value = (raw or "").strip().lower()
    if value in {"ios", "iphone"}:
        return "ios"
    if value in {"android"}:
        return "android"
    if value in {"staging", "both", ""}:
        return "both"
    raise ReleaseNotesError(f"unsupported release notes platform: {raw}")


def normalize_mode(raw: str) -> str:
    value = (raw or "preview").strip().lower()
    if value not in ALLOWED_MODES:
        raise ReleaseNotesError(f"unsupported release notes mode: {raw}")
    return value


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
    if resolved != sha:
        raise ReleaseNotesError(f"commit SHA does not resolve: {sha}")
    return resolved


def resolve_branch(explicit: str, repo: pathlib.Path) -> str:
    if explicit:
        return explicit.strip()
    git_branch = git_output(["rev-parse", "--abbrev-ref", "HEAD"], repo)
    if git_branch and git_branch != "HEAD":
        return git_branch
    branch = (os.environ.get("GITHUB_REF_NAME") or os.environ.get("GITHUB_HEAD_REF") or git_branch).strip()
    if branch == "HEAD":
        branch = (os.environ.get("GITHUB_HEAD_REF") or "").strip()
    return branch


def checkout_head(repo: pathlib.Path) -> str:
    return git_output(["rev-parse", "HEAD"], repo)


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
    previous_version = str(payload.get("previousVersion") or "").strip()
    if previous_version and not VERSION_RE.fullmatch(previous_version):
        raise ReleaseNotesError(f"invalid previousVersion: {previous_version}")
    previous_release_commit = str(payload.get("previousReleaseCommit") or "").strip()
    if not SHA_RE.fullmatch(previous_release_commit):
        raise ReleaseNotesError("previousReleaseCommit must be a 40-character SHA")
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
        if included and not commit:
            raise ReleaseNotesError(f"{jira_id} included items require a commit SHA")
        backend_commit = str(item.get("backendStagingCommit") or "").strip()
        if backend_commit and not SHA_RE.fullmatch(backend_commit):
            raise ReleaseNotesError(f"{jira_id} backendStagingCommit must be a 40-character SHA")
        backend_evidence = str(item.get("backendStagingEvidence") or "").strip()
        relist_reason = str(item.get("relistReason") or "").strip()
        if included and scope in {"backend", "client+backend"} and backend_ready:
            if not backend_commit or not backend_evidence:
                raise ReleaseNotesError(
                    f"{jira_id} backend staging evidence is required before listing"
                )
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
                "backendStagingCommit": backend_commit,
                "backendStagingEvidence": backend_evidence,
                "relistReason": relist_reason,
            }
        )
    payload["items"] = normalized
    payload["version"] = version
    payload["previousVersion"] = previous_version
    payload["previousReleaseCommit"] = previous_release_commit
    return payload


def previous_version_ref(previous_version: str, repo: pathlib.Path) -> str:
    if not previous_version:
        return ""
    for candidate in (
        f"refs/remotes/origin/version/{previous_version}",
        f"refs/heads/version/{previous_version}",
        f"origin/version/{previous_version}",
        f"version/{previous_version}",
    ):
        if git_ok(["rev-parse", "--verify", f"{candidate}^{{commit}}"], repo):
            return git_output(["rev-parse", "--verify", f"{candidate}^{{commit}}"], repo)
    return ""


def item_in_release_scope(item: dict, manifest: dict, build_sha: str, repo: pathlib.Path) -> bool:
    if not item["included"]:
        return False
    commit = item["commit"]
    if not commit_exists(commit, repo):
        raise ReleaseNotesError(f"{item['jiraId']} commit is not in this repository: {commit}")
    previous = manifest["previousReleaseCommit"]
    if not commit_exists(previous, repo):
        raise ReleaseNotesError(f"previousReleaseCommit is not in this repository: {previous}")
    if not is_ancestor(previous, build_sha, repo):
        raise ReleaseNotesError(
            "previousReleaseCommit is not an ancestor of the build SHA"
        )
    previous_tip = previous_version_ref(manifest.get("previousVersion") or "", repo)
    already_released = is_ancestor(commit, previous, repo)
    if previous_tip:
        already_released = already_released or is_ancestor(commit, previous_tip, repo)
    if already_released and not item["relistReason"]:
        return False
    if not is_ancestor(commit, build_sha, repo):
        return False
    return True


def item_visible(item: dict, platform: str, manifest: dict, build_sha: str, repo: pathlib.Path) -> bool:
    if not item_in_release_scope(item, manifest, build_sha, repo):
        return False
    if item["scope"] in {"backend", "client+backend"}:
        if not item["backendStagingReady"]:
            return False
        if not item["backendStagingCommit"] or not item["backendStagingEvidence"]:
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
    repo: pathlib.Path,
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
        if item_visible(item, platform, manifest, sha, repo):
            lines.append(format_item(item))
    return "\n".join(lines) + "\n"


def read_pubspec_version_from_worktree(repo: pathlib.Path) -> str:
    pubspec = repo / "apps/mobile/pubspec.yaml"
    return parse_pubspec_version(pubspec.read_text(encoding="utf-8"))


def read_pubspec_version_from_commit(sha: str, repo: pathlib.Path) -> str:
    try:
        raw = subprocess.check_output(
            ["git", "show", f"{sha}:apps/mobile/pubspec.yaml"],
            cwd=str(repo),
            text=True,
            stderr=subprocess.DEVNULL,
        )
    except (subprocess.CalledProcessError, FileNotFoundError) as error:
        raise ReleaseNotesError(f"pubspec missing from commit {sha}") from error
    return parse_pubspec_version(raw)


def parse_pubspec_version(raw: str) -> str:
    for line in raw.splitlines():
        if line.startswith("version:"):
            value = line.split(":", 1)[1].strip()
            version = value.split("+", 1)[0]
            if not VERSION_RE.fullmatch(version):
                raise ReleaseNotesError(f"invalid pubspec marketing version: {version}")
            return version
    raise ReleaseNotesError("pubspec marketing version missing")


def assert_distribution_identity(
    *,
    version: str,
    sha: str,
    branch: str,
    repo: pathlib.Path,
    manifest_override: str,
) -> None:
    if manifest_override:
        raise ReleaseNotesError("distribution cannot override the release manifest")
    if os.environ.get("PZD_RELEASE_NOTES"):
        raise ReleaseNotesError("distribution cannot override release notes")
    run_attempt = (os.environ.get("GITHUB_RUN_ATTEMPT") or "").strip()
    if run_attempt and run_attempt != "1":
        raise ReleaseNotesError(
            "distribution approval cannot be reused by rerunning a previous workflow"
        )
    head = checkout_head(repo)
    if sha != head:
        raise ReleaseNotesError(f"build SHA {sha} does not match checkout HEAD {head}")
    github_sha = (os.environ.get("GITHUB_SHA") or "").strip()
    if github_sha and github_sha != head:
        raise ReleaseNotesError(f"GITHUB_SHA {github_sha} does not match checkout HEAD {head}")
    expected_branch = f"version/{version}"
    actual_branch = resolve_branch("", repo)
    if (
        branch != expected_branch
        or actual_branch != expected_branch
        or not VERSION_BRANCH_RE.fullmatch(branch)
    ):
        raise ReleaseNotesError(
            f"distribution requires branch {expected_branch}, got {branch} / checkout {actual_branch}"
        )
    commit_version = read_pubspec_version_from_commit(sha, repo)
    if commit_version != version:
        raise ReleaseNotesError(
            f"commit pubspec {commit_version} does not match requested version {version}"
        )


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--sha", default="")
    parser.add_argument("--branch", default="")
    parser.add_argument("--platform", default="staging")
    parser.add_argument("--manifest", default="")
    parser.add_argument("--repo", default=str(REPO_ROOT))
    parser.add_argument("--mode", default="preview")
    args = parser.parse_args(argv[1:])

    repo = pathlib.Path(args.repo).resolve()
    version = args.version.strip()
    build = str(args.build).strip()
    platform = normalize_platform(args.platform)
    mode = normalize_mode(args.mode)
    sha = resolve_sha(args.sha.strip(), repo)
    branch = resolve_branch(args.branch.strip(), repo)
    validate_identity(version, build, sha, branch)

    if mode == "distribute":
        assert_distribution_identity(
            version=version,
            sha=sha,
            branch=branch,
            repo=repo,
            manifest_override=args.manifest.strip(),
        )
        pubspec_version = read_pubspec_version_from_commit(sha, repo)
        manifest = load_manifest_from_commit(version, sha, repo)
    else:
        if args.manifest:
            pubspec_version = read_pubspec_version_from_worktree(repo)
            manifest = load_manifest_file(pathlib.Path(args.manifest), version)
        else:
            pubspec_version = read_pubspec_version_from_commit(sha, repo)
            manifest = load_manifest_from_commit(version, sha, repo)

    if version != pubspec_version:
        raise ReleaseNotesError(
            f"requested version {version} does not match pubspec {pubspec_version}"
        )

    sys.stdout.write(
        render_notes(
            version=version,
            build=build,
            sha=sha,
            branch=branch,
            platform=platform,
            manifest=manifest,
            repo=repo,
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
