#!/usr/bin/env python3
"""Regression tests for Jira-based staging release notes and distribution gates."""
from __future__ import annotations

import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent
REPO = ROOT.parents[2]
sys.path.insert(0, str(ROOT))

import pzd_pubspec_marketing_version as marketing  # noqa: E402
import pzd_staging_release_notes as notes  # noqa: E402

HEAD_SHA = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(REPO), text=True).strip()
BRANCH = "feature/PZD-70-jira-release-notes"
PREVIOUS_RELEASE_COMMIT = "63176507f3abecb3f1691fe95d8ad68884a55883"
PZD70_COMMIT = "18432cc39f0883b6cb566bd16fca3ebc2bdf1f2b"
CURRENT_RELEASE_COMMIT = HEAD_SHA


def write_manifest(
    path: pathlib.Path,
    items: list[dict],
    version: str = "0.0.10",
    previous_release_commit: str = PREVIOUS_RELEASE_COMMIT,
) -> None:
    path.write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "version": version,
                "previousVersion": "0.0.9",
                "previousReleaseCommit": previous_release_commit,
                "items": items,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )


def sample_item(**overrides: object) -> dict:
    item = {
        "jiraId": "PZD-70",
        "titleTr": "Jira bazlı staging release notes",
        "testerCheckTr": "Release notes alanında Türkçe test maddesinin göründüğünü doğrula.",
        "scope": "client",
        "platforms": ["ios", "android"],
        "included": True,
        "backendStagingReady": True,
        "commit": CURRENT_RELEASE_COMMIT,
        "backendStagingCommit": "",
        "backendStagingEvidence": "",
        "relistReason": "",
    }
    item.update(overrides)
    return item


def notes_section(output: str) -> str:
    marker = "Test Edilecek Yenilikler\n"
    return output.split(marker, 1)[1] if marker in output else output


def run_notes(
    manifest: pathlib.Path,
    platform: str = "ios",
    version: str | None = None,
    extra: list[str] | None = None,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    marketing_version = version or marketing.read_pubspec_version()[0]
    command = [
        sys.executable,
        str(ROOT / "pzd_staging_release_notes.py"),
        "--version",
        marketing_version,
        "--build",
        "3",
        "--sha",
        HEAD_SHA,
        "--branch",
        BRANCH,
        "--platform",
        platform,
        "--manifest",
        str(manifest),
        "--mode",
        "preview",
    ]
    if extra:
        command.extend(extra)
    merged = os.environ.copy()
    if env:
        merged.update(env)
    return subprocess.run(
        command,
        cwd=str(REPO),
        text=True,
        capture_output=True,
        env=merged,
    )


def init_temp_repo(repo: pathlib.Path) -> None:
    subprocess.check_call(["git", "init"], cwd=str(repo), stdout=subprocess.DEVNULL)
    subprocess.check_call(["git", "config", "user.email", "pzd@example.test"], cwd=str(repo))
    subprocess.check_call(["git", "config", "user.name", "PZD Test"], cwd=str(repo))


def isolated_env(**overrides: str) -> dict[str, str]:
    env = os.environ.copy()
    for key in (
        "GITHUB_SHA",
        "GITHUB_REF_NAME",
        "GITHUB_HEAD_REF",
        "GITHUB_RUN_ATTEMPT",
        "PZD_RELEASE_NOTES",
    ):
        env.pop(key, None)
    env.update(overrides)
    return env


class ReleaseNotesTests(unittest.TestCase):
    def test_single_jira_task_release(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "one.json"
            write_manifest(manifest, [sample_item()])
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Puzzle Duel Staging", result.stdout)
            self.assertIn("PZD-70 — Jira bazlı staging release notes.", result.stdout)
            self.assertEqual(notes_section(result.stdout).count("PZD-70"), 1)

    def test_multiple_jira_tasks_release(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "many.json"
            write_manifest(
                manifest,
                [
                    sample_item(),
                    sample_item(
                        jiraId="PZD-71",
                        titleTr="İkinci geliştirme",
                        testerCheckTr="İkinci maddenin listede olduğunu doğrula.",
                    ),
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("PZD-70 —", result.stdout)
            self.assertIn("PZD-71 —", result.stdout)

    def test_cumulative_release_notes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "cumulative.json"
            write_manifest(manifest, [sample_item()])
            first = run_notes(manifest)
            write_manifest(
                manifest,
                [
                    sample_item(),
                    sample_item(
                        jiraId="PZD-72",
                        titleTr="Sonraki geliştirme",
                        testerCheckTr="Önceki maddenin kaybolmadığını doğrula.",
                    ),
                ],
            )
            second = run_notes(manifest)
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertIn("PZD-70 —", second.stdout)
            self.assertIn("PZD-72 —", second.stdout)

    def test_duplicate_jira_id_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "dup.json"
            write_manifest(manifest, [sample_item(), sample_item(titleTr="Tekrar")])
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("duplicate Jira ID", result.stderr + result.stdout)

    def test_invalid_jira_id_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "bad.json"
            write_manifest(manifest, [sample_item(jiraId="TASK-70")])
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("invalid Jira ID", result.stderr + result.stdout)

    def test_empty_manifest_keeps_identity_and_section(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "empty.json"
            write_manifest(manifest, [])
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("version=", result.stdout)
            self.assertIn("Test Edilecek Yenilikler", result.stdout)
            self.assertNotIn("PZD-", notes_section(result.stdout))

    def test_missing_manifest_fails_closed(self) -> None:
        result = subprocess.run(
            [
                sys.executable,
                str(ROOT / "pzd_staging_release_notes.py"),
                "--version",
                marketing.read_pubspec_version()[0],
                "--build",
                "3",
                "--sha",
                HEAD_SHA,
                "--branch",
                BRANCH,
                "--platform",
                "ios",
                "--manifest",
                str(REPO / "docs/releases/missing-release.json"),
            ],
            cwd=str(REPO),
            text=True,
            capture_output=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("release manifest missing", result.stderr + result.stdout)

    def test_invalid_manifest_fails_closed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "broken.json"
            manifest.write_text("{not-json", encoding="utf-8")
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("not valid JSON", result.stderr + result.stdout)

    def test_version_must_match_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "mismatch.json"
            write_manifest(manifest, [sample_item()], version="0.0.8")
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("does not match", result.stderr + result.stdout)

    def test_ios_and_android_platform_filtering(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "platform.json"
            write_manifest(
                manifest,
                [
                    sample_item(jiraId="PZD-70", platforms=["ios", "android"]),
                    sample_item(
                        jiraId="PZD-81",
                        titleTr="Yalnız iOS değişikliği",
                        testerCheckTr="Bu madde Android notlarında görünmemeli.",
                        platforms=["ios"],
                    ),
                    sample_item(
                        jiraId="PZD-82",
                        titleTr="Yalnız Android değişikliği",
                        testerCheckTr="Bu madde iOS notlarında görünmemeli.",
                        platforms=["android"],
                    ),
                ],
            )
            ios = run_notes(manifest, platform="ios")
            android = run_notes(manifest, platform="android")
            self.assertEqual(ios.returncode, 0, ios.stderr)
            self.assertEqual(android.returncode, 0, android.stderr)
            self.assertIn("PZD-81 —", ios.stdout)
            self.assertNotIn("PZD-82 —", ios.stdout)
            self.assertIn("PZD-82 —", android.stdout)
            self.assertNotIn("PZD-81 —", android.stdout)

    def test_turkish_characters_are_preserved(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "tr.json"
            write_manifest(
                manifest,
                [
                    sample_item(
                        titleTr="Ödül çerçevesi ve ışık geçişi",
                        testerCheckTr="ŞĞÜİÖÇ karakterlerinin bozulmadan göründüğünü doğrula.",
                    )
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Ödül çerçevesi ve ışık geçişi", result.stdout)
            self.assertIn("ŞĞÜİÖÇ", result.stdout)

    def test_identity_fields_are_exact(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "identity.json"
            write_manifest(manifest, [sample_item()])
            result = run_notes(manifest)
            version = marketing.read_pubspec_version()[0]
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn(f"version={version}", result.stdout)
            self.assertIn("build=3", result.stdout)
            self.assertIn(f"sha={HEAD_SHA}", result.stdout)
            self.assertIn(f"branch={BRANCH}", result.stdout)

    def test_backend_item_hidden_until_staging_ready(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "backend.json"
            write_manifest(
                manifest,
                [
                    sample_item(
                        jiraId="PZD-90",
                        titleTr="Backend düzeltmesi",
                        testerCheckTr="Staging ortamında doğrula.",
                        scope="backend",
                        backendStagingReady=False,
                    )
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn("PZD-90", notes_section(result.stdout))

    def test_backend_ready_without_staging_evidence_fails_closed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "backend-ready.json"
            write_manifest(
                manifest,
                [
                    sample_item(
                        jiraId="PZD-90",
                        titleTr="Backend düzeltmesi",
                        testerCheckTr="Staging ortamında doğrula.",
                        scope="backend",
                        backendStagingReady=True,
                    )
                ],
            )
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("backend staging evidence", result.stderr + result.stdout)

    def test_backend_item_with_staging_evidence_is_listed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "backend-evidence.json"
            write_manifest(
                manifest,
                [
                    sample_item(
                        jiraId="PZD-90",
                        titleTr="Backend düzeltmesi",
                        testerCheckTr="Staging ortamında doğrula.",
                        scope="backend",
                        backendStagingReady=True,
                        backendStagingCommit=PZD70_COMMIT,
                        backendStagingEvidence="staging CD recorded for this backend SHA",
                    )
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("PZD-90 —", result.stdout)

    def test_excluded_and_previous_release_items_are_omitted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "excluded.json"
            write_manifest(
                manifest,
                [
                    sample_item(included=False, titleTr="Henüz dahil değil", commit=""),
                    sample_item(
                        jiraId="PZD-69",
                        titleTr="Önceki release işi",
                        testerCheckTr="Bu madde 0.0.10 listesinde olmamalı.",
                        included=True,
                        commit=PREVIOUS_RELEASE_COMMIT,
                    ),
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn("PZD-70", notes_section(result.stdout))
            self.assertNotIn("PZD-69", notes_section(result.stdout))

    def test_included_flag_without_commit_fails_closed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "no-commit.json"
            write_manifest(manifest, [sample_item(commit="")])
            result = run_notes(manifest)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("require a commit SHA", result.stderr + result.stdout)

    def test_main_only_commit_is_omitted_from_build_notes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = pathlib.Path(tmp)
            init_temp_repo(repo)
            (repo / "apps/mobile").mkdir(parents=True)
            (repo / "docs/releases").mkdir(parents=True)
            version = marketing.read_pubspec_version()[0]
            (repo / "apps/mobile/pubspec.yaml").write_text(f"version: {version}+1\n", encoding="utf-8")
            (repo / "README").write_text("baseline\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "baseline"], cwd=str(repo), stdout=subprocess.DEVNULL)
            baseline = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            subprocess.check_call(["git", "checkout", "-b", "feature/release"], cwd=str(repo), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            write_manifest(
                repo / "docs/releases" / f"{version}.json",
                [sample_item(commit=baseline)],
                version=version,
                previous_release_commit=baseline,
            )
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "release item"], cwd=str(repo), stdout=subprocess.DEVNULL)
            release_sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            subprocess.check_call(["git", "checkout", "-b", "main-only", baseline], cwd=str(repo), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            (repo / "main-only.txt").write_text("main only\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "main only"], cwd=str(repo), stdout=subprocess.DEVNULL)
            main_only = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            write_manifest(
                repo / "preview.json",
                [
                    sample_item(
                        jiraId="PZD-91",
                        titleTr="Yalnız main işi",
                        testerCheckTr="Bu madde release notlarında olmamalı.",
                        commit=main_only,
                    )
                ],
                version=version,
                previous_release_commit=baseline,
            )
            result = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    version,
                    "--build",
                    "3",
                    "--sha",
                    release_sha,
                    "--branch",
                    "feature/release",
                    "--platform",
                    "ios",
                    "--manifest",
                    str(repo / "preview.json"),
                    "--repo",
                    str(repo),
                ],
                cwd=str(repo),
                text=True,
                capture_output=True,
                env=isolated_env(),
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn("PZD-91", notes_section(result.stdout))

    def test_short_sha_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "sha.json"
            write_manifest(manifest, [sample_item()])
            result = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    marketing.read_pubspec_version()[0],
                    "--build",
                    "3",
                    "--sha",
                    "abc123",
                    "--branch",
                    BRANCH,
                    "--manifest",
                    str(manifest),
                ],
                cwd=str(REPO),
                text=True,
                capture_output=True,
            )
            self.assertNotEqual(result.returncode, 0)

    def test_notes_are_read_from_the_verified_commit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = pathlib.Path(tmp)
            init_temp_repo(repo)
            (repo / "apps/mobile").mkdir(parents=True)
            (repo / "docs/releases").mkdir(parents=True)
            version = marketing.read_pubspec_version()[0]
            (repo / "apps/mobile/pubspec.yaml").write_text(f"version: {version}+1\n", encoding="utf-8")
            (repo / "README").write_text("baseline\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "baseline"], cwd=str(repo), stdout=subprocess.DEVNULL)
            baseline = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            (repo / "feature.txt").write_text("included work\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "feature"], cwd=str(repo), stdout=subprocess.DEVNULL)
            feature = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            write_manifest(
                repo / "docs/releases" / f"{version}.json",
                [sample_item(commit=feature)],
                version=version,
                previous_release_commit=baseline,
            )
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "manifest"], cwd=str(repo), stdout=subprocess.DEVNULL)
            sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            write_manifest(
                repo / "docs/releases" / f"{version}.json",
                [sample_item(titleTr="Çalışma kopyası değişti", commit=feature)],
                version=version,
                previous_release_commit=baseline,
            )
            result = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    version,
                    "--build",
                    "3",
                    "--sha",
                    sha,
                    "--branch",
                    BRANCH,
                    "--platform",
                    "ios",
                    "--repo",
                    str(repo),
                ],
                cwd=str(repo),
                text=True,
                capture_output=True,
                env=isolated_env(),
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Jira bazlı staging release notes", result.stdout)
            self.assertNotIn("Çalışma kopyası değişti", result.stdout)

    def test_repo_manifest_matches_current_marketing_version(self) -> None:
        version = marketing.read_pubspec_version()[0]
        path = REPO / "docs" / "releases" / f"{version}.json"
        payload = notes.parse_manifest(path.read_text(encoding="utf-8"), version)
        ids = [item["jiraId"] for item in payload["items"]]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertNotIn("PZD-26", ids)
        self.assertEqual(payload["previousVersion"], "0.0.9")
        self.assertEqual(payload["previousReleaseCommit"], PREVIOUS_RELEASE_COMMIT)
        self.assertTrue(notes.is_ancestor(PZD70_COMMIT, HEAD_SHA, REPO))
        self.assertTrue(notes.is_ancestor(payload["previousReleaseCommit"], HEAD_SHA, REPO))
        for item in payload["items"]:
            self.assertTrue(item["included"])
            self.assertTrue(notes.is_ancestor(item["commit"], HEAD_SHA, REPO))

    def test_distribution_rejects_manifest_override_and_feature_branch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "override.json"
            write_manifest(manifest, [sample_item()])
            override = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    marketing.read_pubspec_version()[0],
                    "--build",
                    "3",
                    "--sha",
                    HEAD_SHA,
                    "--branch",
                    BRANCH,
                    "--platform",
                    "ios",
                    "--manifest",
                    str(manifest),
                    "--mode",
                    "distribute",
                ],
                cwd=str(REPO),
                text=True,
                capture_output=True,
                env=isolated_env(),
            )
            self.assertNotEqual(override.returncode, 0)
            self.assertIn("cannot override the release manifest", override.stderr + override.stdout)
            feature = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    marketing.read_pubspec_version()[0],
                    "--build",
                    "3",
                    "--sha",
                    HEAD_SHA,
                    "--branch",
                    BRANCH,
                    "--platform",
                    "ios",
                    "--mode",
                    "distribute",
                ],
                cwd=str(REPO),
                text=True,
                capture_output=True,
                env=isolated_env(),
            )
            self.assertNotEqual(feature.returncode, 0)
            self.assertIn("distribution requires branch", feature.stderr + feature.stdout)

    def test_distribution_rejects_sha_head_mismatch_and_notes_override(self) -> None:
        mismatch = subprocess.run(
            [
                sys.executable,
                str(ROOT / "pzd_staging_release_notes.py"),
                "--version",
                marketing.read_pubspec_version()[0],
                "--build",
                "3",
                "--sha",
                PZD70_COMMIT,
                "--branch",
                "version/0.0.9",
                "--platform",
                "ios",
                "--mode",
                "distribute",
            ],
            cwd=str(REPO),
            text=True,
            capture_output=True,
            env=isolated_env(),
        )
        self.assertNotEqual(mismatch.returncode, 0)
        self.assertIn("does not match checkout HEAD", mismatch.stderr + mismatch.stdout)
        notes_override = subprocess.run(
            [
                sys.executable,
                str(ROOT / "pzd_staging_release_notes.py"),
                "--version",
                marketing.read_pubspec_version()[0],
                "--build",
                "3",
                "--sha",
                HEAD_SHA,
                "--branch",
                "version/0.0.9",
                "--platform",
                "ios",
                "--mode",
                "distribute",
            ],
            cwd=str(REPO),
            text=True,
            capture_output=True,
            env=isolated_env(PZD_RELEASE_NOTES="manual notes"),
        )
        self.assertNotEqual(notes_override.returncode, 0)
        self.assertIn("cannot override release notes", notes_override.stderr + notes_override.stdout)

    def test_distribution_rerun_cannot_reuse_approval(self) -> None:
        result = subprocess.run(
            [
                sys.executable,
                str(ROOT / "pzd_staging_release_notes.py"),
                "--version",
                marketing.read_pubspec_version()[0],
                "--build",
                "3",
                "--sha",
                HEAD_SHA,
                "--branch",
                "version/0.0.9",
                "--platform",
                "ios",
                "--mode",
                "distribute",
            ],
            cwd=str(REPO),
            text=True,
            capture_output=True,
            env=isolated_env(GITHUB_RUN_ATTEMPT="2"),
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("cannot be reused by rerunning", result.stderr + result.stdout)

    def test_android_distribution_is_not_triggered_by_push(self) -> None:
        workflow = (REPO / ".github/workflows/android-firebase-staging.yml").read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch", workflow)
        self.assertIn("owner_approved_distribute", workflow)
        self.assertNotIn("if: github.event_name == 'push' && startsWith(github.ref, 'refs/heads/version/')", workflow)
        self.assertIn("github.event_name == 'workflow_dispatch'", workflow)
        self.assertIn("github.run_attempt == 1", workflow)
        self.assertIn("PZD_OWNER_DISTRIBUTE", workflow)
        self.assertIn("docs/releases/**", workflow)
        self.assertNotIn('test "$MARKETING_VERSION" = "0.0.9"', workflow)
        self.assertIn("--mode distribute", workflow)

    def test_ios_distribution_requires_owner_approval(self) -> None:
        workflow = (REPO / ".github/workflows/ios-firebase-staging.yml").read_text(encoding="utf-8")
        self.assertIn("owner_approved_distribute", workflow)
        self.assertIn(
            "if: github.event_name == 'workflow_dispatch' && github.event.inputs.owner_approved_distribute == 'true' && github.run_attempt == 1",
            workflow,
        )
        self.assertNotIn("if: github.event_name == 'push'", workflow)
        self.assertIn("docs/releases/**", workflow)
        self.assertNotIn('test "$MARKETING_VERSION" = "0.0.9"', workflow)

    def test_production_jobs_do_not_distribute(self) -> None:
        pzd52 = (REPO / ".github/workflows/pzd52-native-firebase.yml").read_text(encoding="utf-8")
        self.assertIn("android-production", pzd52)
        self.assertIn("ios-production", pzd52)
        production_android = pzd52.split("android-production:", 1)[1].split("ios-staging:", 1)[0]
        production_ios = pzd52.split("ios-production:", 1)[1].split("ios-distribute-owner-uat:", 1)[0]
        self.assertNotIn("appdistribution:distribute", production_android)
        self.assertNotIn("appdistribution:distribute", production_ios)
        self.assertIn("distribute_ios_owner_uat == 'true'", pzd52)
        self.assertIn("owner_approved_distribute == 'true'", pzd52)
        self.assertIn("github.run_attempt == 1", pzd52)
        self.assertIn("docs/releases/**", pzd52)
        self.assertNotIn('test "$MARKETING_VERSION" = "0.0.9"', pzd52)
        self.assertNotIn("pzd-0.0.9-android-staging", pzd52)

    def test_distribution_mode_accepts_matching_version_branch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = pathlib.Path(tmp)
            init_temp_repo(repo)
            (repo / "apps/mobile").mkdir(parents=True)
            (repo / "docs/releases").mkdir(parents=True)
            version = marketing.read_pubspec_version()[0]
            (repo / "apps/mobile/pubspec.yaml").write_text(f"version: {version}+1\n", encoding="utf-8")
            (repo / "README").write_text("baseline\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "baseline"], cwd=str(repo), stdout=subprocess.DEVNULL)
            baseline = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            (repo / "feature.txt").write_text("included work\n", encoding="utf-8")
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "feature"], cwd=str(repo), stdout=subprocess.DEVNULL)
            feature = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            write_manifest(
                repo / "docs/releases" / f"{version}.json",
                [sample_item(commit=feature)],
                version=version,
                previous_release_commit=baseline,
            )
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "manifest"], cwd=str(repo), stdout=subprocess.DEVNULL)
            subprocess.check_call(
                ["git", "checkout", "-b", f"version/{version}"],
                cwd=str(repo),
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            result = subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "pzd_staging_release_notes.py"),
                    "--version",
                    version,
                    "--build",
                    "3",
                    "--sha",
                    sha,
                    "--branch",
                    f"version/{version}",
                    "--platform",
                    "ios",
                    "--mode",
                    "distribute",
                    "--repo",
                    str(repo),
                ],
                cwd=str(repo),
                text=True,
                capture_output=True,
                env=isolated_env(),
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("PZD-70 —", result.stdout)
            self.assertIn(f"branch=version/{version}", result.stdout)

    def test_distribution_script_rejects_manual_notes_override(self) -> None:
        script = (ROOT / "ios_staging_adhoc_distribution.sh").read_text(encoding="utf-8")
        self.assertIn("Refusing manual release notes override", script)
        self.assertIn("--mode \"$NOTES_MODE\"", script)
        self.assertIn("GITHUB_RUN_ATTEMPT", script)


if __name__ == "__main__":
    unittest.main()
