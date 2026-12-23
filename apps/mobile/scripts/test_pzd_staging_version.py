#!/usr/bin/env python3
"""Regression tests for centralized staging versioning and monotonic builds."""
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

import pzd_next_staging_build_number as builds  # noqa: E402
import pzd_pubspec_marketing_version as marketing  # noqa: E402
import pzd_staging_release_notes as notes  # noqa: E402


class StagingVersionTests(unittest.TestCase):
    def test_pubspec_marketing_version_is_0_0_10(self) -> None:
        version, fallback = marketing.read_pubspec_version()
        self.assertEqual(version, "0.0.10")
        self.assertTrue(fallback.isdigit())

    def test_next_build_is_one_when_firebase_is_empty(self) -> None:
        self.assertEqual(builds.next_build_number([]), 1)

    def test_next_build_exceeds_existing_firebase_max(self) -> None:
        releases = [
            {"displayVersion": "0.0.1", "buildVersion": "1"},
            {"displayVersion": "0.0.1", "buildVersion": "1"},
            {"displayVersion": "0.0.7", "buildVersion": "4"},
        ]
        self.assertEqual(builds.max_build_from_releases(releases), 4)
        self.assertEqual(builds.next_build_number(releases), 5)

    def test_marketing_version_change_does_not_reset_build(self) -> None:
        releases = [{"displayVersion": "0.0.1", "buildVersion": "9"}]
        self.assertEqual(builds.next_build_number(releases), 10)

    def test_cli_fixture_allocation_is_monotonic(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            fixture = pathlib.Path(tmp) / "releases.json"
            fixture.write_text(
                json.dumps({"releases": [{"buildVersion": "1"}, {"buildVersion": "2"}]}),
                encoding="utf-8",
            )
            output = subprocess.check_output(
                [
                    sys.executable,
                    str(ROOT / "pzd_next_staging_build_number.py"),
                    "--app",
                    "1:450107669068:ios:86859a85eb442fc77052e9",
                    "--releases-json",
                    str(fixture),
                ],
                text=True,
            )
            self.assertEqual(output.strip(), "3")

    def test_release_notes_include_version_build_sha_and_branch(self) -> None:
        sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=str(REPO), text=True).strip()
        output = subprocess.check_output(
            [
                sys.executable,
                str(ROOT / "pzd_staging_release_notes.py"),
                "--version",
                "0.0.10",
                "--build",
                "3",
                "--sha",
                sha,
                "--branch",
                "feature/PZD-70-jira-release-notes",
                "--platform",
                "ios",
                "--manifest",
                str(REPO / "docs/releases/0.0.10.json"),
                "--mode",
                "preview",
            ],
            cwd=str(REPO),
            text=True,
        )
        self.assertIn("version=0.0.10", output)
        self.assertIn("build=3", output)
        self.assertIn(f"sha={sha}", output)
        self.assertIn("branch=feature/PZD-70-jira-release-notes", output)
        self.assertIn("Test Edilecek Yenilikler", output)

    def test_distribution_scripts_and_workflows_use_central_versioning(self) -> None:
        ios_script = (ROOT / "ios_staging_adhoc_distribution.sh").read_text(encoding="utf-8")
        release_script = (ROOT / "ios_staging_release_build.sh").read_text(encoding="utf-8")
        ios_workflow = (REPO / ".github/workflows/ios-firebase-staging.yml").read_text(encoding="utf-8")
        android_workflow = (REPO / ".github/workflows/android-firebase-staging.yml").read_text(
            encoding="utf-8"
        )
        self.assertIn("pzd_pubspec_marketing_version.py", release_script)
        self.assertIn("--build-name=", release_script)
        self.assertIn("--build-number=", release_script)
        self.assertIn("pzd_next_staging_build_number.py", ios_script)
        self.assertIn("CFBundleShortVersionString", ios_script)
        self.assertIn("CFBundleVersion", ios_script)
        self.assertIn("internal-testers", ios_script)
        self.assertIn("internal-testers", ios_workflow)
        self.assertIn("pzd-ios-firebase-staging-distribute", ios_workflow)
        self.assertIn("pzd_next_staging_build_number.py", android_workflow)
        self.assertIn("internal-testers", android_workflow)
        self.assertIn("pzd_verify_android_apk_version.sh", android_workflow)
        self.assertNotIn("pzd-owner-uat", ios_workflow)
        self.assertNotIn("0.0.1+1", (ROOT.parent / "pubspec.yaml").read_text(encoding="utf-8"))
        self.assertIn("owner_approved_distribute", android_workflow)
        self.assertNotIn(
            "if: github.event_name == 'push' && startsWith(github.ref, 'refs/heads/version/')",
            android_workflow,
        )


if __name__ == "__main__":
    unittest.main()
