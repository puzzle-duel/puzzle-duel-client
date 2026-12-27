#!/usr/bin/env python3
"""PZD-76: verify workflow routing and secret-free preflight. Never signs/uploads."""
import os
import pathlib
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORKFLOW = (ROOT / ".github/workflows/ios-firebase-staging.yml").read_text()
SCRIPT = ROOT / ".github/scripts/pzd_ios_staging_ci_verify.sh"
GATE = ROOT / "apps/mobile/scripts/pzd_ios_staging_distribution_gate.sh"
SIGNED = ROOT / "apps/mobile/scripts/ios_staging_adhoc_distribution.sh"
SHA = "a" * 40

def job_blocks():
    # These are the top-level jobs in this checked-in workflow, not YAML
    # step names or nested mappings. Pin the conditions and execution order.
    parts = re.split(r"(?m)^  ([a-z][a-z0-9_-]*):\s*$", WORKFLOW.split("\njobs:\n", 1)[1])
    return {parts[i]: parts[i + 1] for i in range(1, len(parts), 2)}


class SingleRunnerWorkflowTest(unittest.TestCase):
    def test_mutually_exclusive_job_guards(self):
        jobs = job_blocks()
        self.assertEqual(set(jobs), {"scope", "verify", "distribute"})
        self.assertIn("uses: ./.github/workflows/ci-scope.yml", jobs["scope"])
        self.assertIn("needs: scope", jobs["verify"])
        self.assertIn("needs.scope.outputs.full != 'false'", jobs["verify"])
        self.assertNotIn("needs:", jobs["distribute"])
        self.assertIn("github.event_name != 'workflow_dispatch' || github.event.inputs.owner_approved_distribute != 'true' || github.run_attempt != 1", jobs["verify"])
        self.assertIn("if: github.event_name == 'workflow_dispatch' && github.event.inputs.owner_approved_distribute == 'true' && github.run_attempt == 1", jobs["distribute"])
        for job in (jobs["verify"], jobs["distribute"]):
            self.assertIn("runs-on: macos-15", job)
            self.assertNotIn("continue-on-error:", job)

    def test_verify_is_secret_free(self):
        verify = job_blocks()["verify"]
        self.assertNotIn("secrets.", verify)
        self.assertNotIn("environment:", verify)
        self.assertNotIn("PZD_OWNER_DISTRIBUTE", verify)
        self.assertNotIn(" --distribute", verify)
        self.assertIn("pzd_ios_staging_ci_verify.sh --unsigned", verify)

    def test_distribution_order_and_cleanup(self):
        distribute = job_blocks()["distribute"]
        self.assertIn("environment: pzd-ios-staging", distribute)
        self.assertEqual(distribute.count("actions/checkout@"), 1)
        self.assertEqual(distribute.count("subosito/flutter-action@"), 1)
        checks = ["pzd_ios_staging_ci_verify.sh --distribution-preflight",
                  "Validate required secrets without printing values",
                  "ios_staging_adhoc_distribution.sh --distribute",
                  "Clean ephemeral signing material"]
        self.assertEqual([distribute.index(x) for x in checks],
                         sorted(distribute.index(x) for x in checks))
        self.assertIn("if: always()", distribute)
        self.assertNotIn(" --unsigned", distribute)
        self.assertIn("|| 'pzd-ios-firebase-staging-distribute'", WORKFLOW)
        self.assertIn("cancel-in-progress: ${{ github.event_name == 'pull_request' }}", WORKFLOW)
        self.assertIn("default: \"false\"", WORKFLOW)  # Owner approval only.
        self.assertNotIn("adaptive_league_enabled:", WORKFLOW)
        self.assertNotIn("PZD_ADAPTIVE_LEAGUE_ENABLED", WORKFLOW)
        self.assertIn("PZD-79 verified staging release note missing", SCRIPT.read_text())
        self.assertIn("PZD-79 verified staging release note missing", SIGNED.read_text())

    def test_permanent_league_has_no_build_switch_and_staging_configs_match(self):
        paths = [
            ".github/workflows/pzd52-native-firebase.yml",
            ".github/workflows/android-firebase-staging.yml",
            ".github/scripts/pzd_ios_staging_ci_verify.sh",
            "apps/mobile/scripts/ios_staging_adhoc_distribution.sh",
            "apps/mobile/scripts/ios_staging_release_build.sh",
        ]
        required = (
            "PZD_PUBLIC_PROFILE_ENABLED", "PZD_PLAYER_PROGRESSION_ENABLED",
            "PZD_PRACTICE_COMBO_FRIENDLY_ENABLED", "PZD_PRACTICE_DYNAMIC_FUN_ENABLED",
            "PZD_PRACTICE_CELESTIAL_FEEDBACK", "PZD_PRACTICE_CELESTIAL_FLOW_ENABLED",
            "PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED", "PZD_TEST_ADS",
        )
        for path in paths:
            with self.subTest(path=path):
                source = (ROOT / path).read_text()
                self.assertNotIn("PZD_ADAPTIVE_LEAGUE_ENABLED", source)
                for flag in required:
                    self.assertIn(flag + "=true", source)

    def test_signed_ipa_remains_verified_before_upload(self):
        signed = SIGNED.read_text()
        self.assertIn("pzd_next_staging_build_number.py", signed)
        self.assertIn("pzd_staging_release_notes.py", signed)
        self.assertIn("codesign --verify --deep --strict", signed)
        self.assertIn("pzd_verify_staging_compiled_config.sh", signed)
        self.assertEqual(signed.count('verify_staging_ipa "$IPA"'), 2)
        self.assertLess(signed.rindex('verify_staging_ipa "$IPA"'),
                        signed.index("firebase appdistribution:distribute"))


class PreflightTest(unittest.TestCase):
    """Exercise the actual shell script with fake, secret-free CI commands."""
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name)
        ci = self.root / ".github/scripts"
        ci.mkdir(parents=True)
        scripts = self.root / "apps/mobile/scripts"
        scripts.mkdir(parents=True)
        (self.root / ".github/workflows").mkdir()
        (self.root / ".github/workflows/ios-firebase-staging.yml").write_text(WORKFLOW)
        self.entry = ci / SCRIPT.name
        shutil.copyfile(SCRIPT, self.entry)
        shutil.copyfile(GATE, scripts / GATE.name)
        (scripts / "pzd_pubspec_marketing_version.py").write_text('print("0.0.10")\n')
        for name in ("test_pzd_staging_version.py", "test_pzd_release_notes.py",
                     "test_pzd_ios_staging_distribution_gate.py",
                     "pzd_staging_release_notes.py"):
            (scripts / name).write_text("pass\n")
        (scripts / "pzd_staging_release_notes.py").write_text(
            'import os\nprint(os.environ.get("PZD_TEST_NOTES", "PZD-78 — league\\nPZD-79 — final engine"))\n'
        )
        (ci / pathlib.Path(__file__).name).write_text("pass\n")
        (scripts / "ios_staging_release_build.sh").write_text("# PZD_IOS_CI_SIGNING\n")
        (scripts / "ios_staging_adhoc_distribution.sh").write_text("# pzd_next_staging_build_number.py\n")
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        for name, content in {
            "git": '#!/bin/sh\nprintf "%s\\n" "$PZD_TEST_SHA"\n',
            "flutter": '#!/bin/sh\nprintf "%s\\n" "$*" >> "$PZD_TEST_TRACE"\n'
                       'if [ "$1" = "${PZD_TEST_FAIL:-}" ]; then exit 7; fi\n',
        }.items():
            path = bin_dir / name
            path.write_text(content)
            path.chmod(0o755)
        self.trace = self.root / "trace"
        self.env = {
            "PATH": str(bin_dir) + os.pathsep + os.environ["PATH"],
            "PZD_TEST_SHA": SHA, "PZD_TEST_TRACE": str(self.trace),
            "GITHUB_ACTIONS": "true", "GITHUB_EVENT_NAME": "workflow_dispatch",
            "GITHUB_RUN_ATTEMPT": "1", "GITHUB_REF": "refs/heads/version/0.0.10",
            "GITHUB_SHA": SHA, "PZD_OWNER_DISTRIBUTE": "1",
            "PZD_IOS_CI_SIGNING": "1", "PZD_FIREBASE_TESTER_GROUP": "internal-testers",
            "PZD_FIREBASE_IOS_APP_ID": "1:450107669068:ios:86859a85eb442fc77052e9",
            "GITHUB_WORKFLOW_REF": "puzzle-duel/puzzle-duel-client/.github/workflows/ios-firebase-staging.yml@refs/heads/version/0.0.10",
        }

    def run_preflight(self, **changes):
        if self.trace.exists():
            self.trace.unlink()
        return subprocess.run(["bash", str(self.entry), "--distribution-preflight"],
                              env={**self.env, **changes}, capture_output=True, text=True)

    def test_approved_preflight_tests_but_never_builds(self):
        result = self.run_preflight()
        self.assertEqual(result.returncode, 0, result.stderr)
        trace = self.trace.read_text()
        self.assertIn("pub get --enforce-lockfile", trace)
        self.assertIn("analyze", trace)
        self.assertIn("test test/app/ios_environment_isolation_test.dart", trace)
        self.assertNotIn("build ios", trace)

    def test_invalid_context_fails_before_quality_or_credentials(self):
        for key, value in {
            "GITHUB_EVENT_NAME": "pull_request",
            "GITHUB_RUN_ATTEMPT": "2",
            "PZD_OWNER_DISTRIBUTE": "0",
            "PZD_IOS_CI_SIGNING": "0",
            "PZD_FIREBASE_TESTER_GROUP": "external",
            "GITHUB_REF": "refs/heads/feature/not-release",
            "GITHUB_SHA": "b" * 40,
            "GITHUB_WORKFLOW_REF": "other",
        }.items():
            with self.subTest(key=key):
                self.assertNotEqual(self.run_preflight(**{key: value}).returncode, 0)
                self.assertFalse(self.trace.exists())

    def test_missing_staging_ready_release_items_stops_before_quality(self):
        for notes in ("PZD-78 — league", "PZD-79 — final engine", ""):
            with self.subTest(notes=notes):
                result = self.run_preflight(PZD_TEST_NOTES=notes)
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(self.trace.exists())

    def test_quality_failure_stops_following_steps(self):
        result = self.run_preflight(PZD_TEST_FAIL="analyze")
        self.assertEqual(result.returncode, 7)
        trace = self.trace.read_text()
        self.assertIn("analyze", trace)
        self.assertNotIn("test test/app/", trace)
        self.assertNotIn("build ios", trace)

    def test_unknown_mode_fails_closed(self):
        result = subprocess.run(["bash", str(self.entry), "--unexpected"],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
