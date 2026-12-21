#!/usr/bin/env python3
"""Regression tests for Jira-based staging release notes and distribution gates."""
from __future__ import annotations

import json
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


def write_manifest(path: pathlib.Path, items: list[dict], version: str = "0.0.9") -> None:
    path.write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "version": version,
                "previousVersion": "0.0.8",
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
        "commit": "",
    }
    item.update(overrides)
    return item


def notes_section(output: str) -> str:
    marker = "Test Edilecek Yenilikler\n"
    return output.split(marker, 1)[1] if marker in output else output


def run_notes(manifest: pathlib.Path, platform: str = "ios", version: str | None = None) -> subprocess.CompletedProcess[str]:
    marketing_version = version or marketing.read_pubspec_version()[0]
    return subprocess.run(
        [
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
        ],
        cwd=str(REPO),
        text=True,
        capture_output=True,
    )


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

    def test_excluded_and_previous_release_items_are_omitted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            manifest = pathlib.Path(tmp) / "excluded.json"
            write_manifest(
                manifest,
                [
                    sample_item(included=False, titleTr="Henüz dahil değil"),
                    sample_item(
                        jiraId="PZD-69",
                        titleTr="Önceki release işi",
                        testerCheckTr="Bu madde 0.0.9 listesinde olmamalı.",
                        included=False,
                    ),
                ],
            )
            result = run_notes(manifest)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn("PZD-70", notes_section(result.stdout))
            self.assertNotIn("PZD-69", notes_section(result.stdout))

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
            subprocess.check_call(["git", "init"], cwd=str(repo), stdout=subprocess.DEVNULL)
            subprocess.check_call(["git", "config", "user.email", "pzd@example.test"], cwd=str(repo))
            subprocess.check_call(["git", "config", "user.name", "PZD Test"], cwd=str(repo))
            (repo / "apps/mobile").mkdir(parents=True)
            (repo / "docs/releases").mkdir(parents=True)
            version = marketing.read_pubspec_version()[0]
            (repo / "apps/mobile/pubspec.yaml").write_text(f"version: {version}+1\n", encoding="utf-8")
            write_manifest(repo / "docs/releases" / f"{version}.json", [sample_item()])
            subprocess.check_call(["git", "add", "."], cwd=str(repo))
            subprocess.check_call(["git", "commit", "-m", "manifest"], cwd=str(repo), stdout=subprocess.DEVNULL)
            sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(repo), text=True).strip()
            write_manifest(
                repo / "docs/releases" / f"{version}.json",
                [sample_item(titleTr="Çalışma kopyası değişti")],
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
        self.assertIn("PZD-70", ids)
        self.assertNotIn("PZD-26", ids)

    def test_android_distribution_is_not_triggered_by_push(self) -> None:
        workflow = (REPO / ".github/workflows/android-firebase-staging.yml").read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch", workflow)
        self.assertIn("owner_approved_distribute", workflow)
        self.assertNotIn("if: github.event_name == 'push' && startsWith(github.ref, 'refs/heads/version/')", workflow)
        self.assertIn("github.event_name == 'workflow_dispatch'", workflow)
        self.assertIn("PZD_OWNER_DISTRIBUTE", workflow)

    def test_ios_distribution_stays_dispatch_only(self) -> None:
        workflow = (REPO / ".github/workflows/ios-firebase-staging.yml").read_text(encoding="utf-8")
        self.assertIn("if: github.event_name == 'workflow_dispatch'", workflow)
        self.assertNotIn("if: github.event_name == 'push'", workflow)

    def test_production_jobs_do_not_distribute(self) -> None:
        pzd52 = (REPO / ".github/workflows/pzd52-native-firebase.yml").read_text(encoding="utf-8")
        self.assertIn("android-production", pzd52)
        self.assertIn("ios-production", pzd52)
        production_android = pzd52.split("android-production:", 1)[1].split("ios-staging:", 1)[0]
        production_ios = pzd52.split("ios-production:", 1)[1].split("ios-distribute-owner-uat:", 1)[0]
        self.assertNotIn("appdistribution:distribute", production_android)
        self.assertNotIn("appdistribution:distribute", production_ios)
        self.assertIn("distribute_ios_owner_uat == 'true'", pzd52)


if __name__ == "__main__":
    unittest.main()
