#!/usr/bin/env python3
"""Staging CI signing gate regression; does not build, sign, deploy, or upload."""
import os
import pathlib
import shutil
import tempfile
import subprocess
import unittest

GATE = pathlib.Path(__file__).with_name("pzd_ios_staging_distribution_gate.sh")
APPROVED = {
    "PZD_IOS_CI_SIGNING": "1",
    "GITHUB_ACTIONS": "true",
    "GITHUB_EVENT_NAME": "workflow_dispatch",
    "GITHUB_RUN_ATTEMPT": "1",
    "PZD_OWNER_DISTRIBUTE": "1",
    "GITHUB_REF": "refs/heads/version/0.0.10",
    "GITHUB_WORKFLOW_REF": (
        "puzzle-duel/puzzle-duel-client/.github/workflows/"
        "ios-firebase-staging.yml@refs/heads/version/0.0.10"
    ),
    "PZD_FIREBASE_TESTER_GROUP": "internal-testers",
}


class LeagueGateTest(unittest.TestCase):
    def run_gate(self, values):
        result = subprocess.run(
            ["bash", str(GATE)],
            env={"PATH": os.environ["PATH"], **values},
            capture_output=True,
            text=True,
        )
        return result.returncode

    def test_local_device_build(self):
        self.assertEqual(self.run_gate({}), 0)

    def test_ci_signing_cannot_bypass_approval(self):
        self.assertNotEqual(self.run_gate({"PZD_IOS_CI_SIGNING": "1"}), 0)
        self.assertNotEqual(self.run_gate({"GITHUB_ACTIONS": "true"}), 0)

    def test_approved_release_dispatch(self):
        self.assertEqual(self.run_gate(APPROVED), 0)

    def test_every_ci_gate_required(self):
        for key in APPROVED:
            with self.subTest(key=key):
                self.assertNotEqual(self.run_gate({**APPROVED, key: ""}), 0)

    def test_reject_other_contexts(self):
        for key, value in {
            "GITHUB_EVENT_NAME": "push",
            "GITHUB_RUN_ATTEMPT": "2",
            "PZD_OWNER_DISTRIBUTE": "0",
            "GITHUB_REF": "refs/heads/main",
            "GITHUB_WORKFLOW_REF": "puzzle-duel/puzzle-duel-client/.github/workflows/pzd52-native-firebase.yml@refs/heads/version/0.0.10",
            "PZD_FIREBASE_TESTER_GROUP": "other",
        }.items():
            with self.subTest(key=key):
                self.assertNotEqual(self.run_gate({**APPROVED, key: value}), 0)

class StagingBuildArgsTest(unittest.TestCase):
    def test_seed_is_optional_under_system_bash_nounset(self):
        # Run the real build script through its compile boundary with harmless
        # stand-ins. On the macOS runner /bin/bash is the legacy system Bash.
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            scripts = root / "scripts"
            scripts.mkdir()
            bin_dir = root / "bin"
            bin_dir.mkdir()
            build = GATE.with_name("ios_staging_release_build.sh")
            shutil.copyfile(build, scripts / build.name)
            shutil.copyfile(GATE, scripts / GATE.name)
            for name, source in {
                "curl": "#!/bin/bash\nprintf 200\n",
                "python3": "#!/bin/bash\nprintf '%s\\n' '0.0.10'\n",
                "flutter": (
                    "#!/bin/bash\n"
                    'if [ "$1" = build ]; then\n'
                    '  printf "%s\\n" "$@" > "$PZD_TEST_BUILD_ARGS"\n'
                    "  exit 77\n"
                    "fi\n"
                    "exit 0\n"
                ),
            }.items():
                stub = bin_dir / name
                stub.write_text(source)
                stub.chmod(0o755)
            for ci in (False, True):
                for seed in ("", "9"):
                    with self.subTest(ci=ci, seed=seed):
                        args_file = root / "build-args.txt"
                        if args_file.exists():
                            args_file.unlink()
                        env = {
                            "PATH": f"{bin_dir}:{os.environ['PATH']}",
                            "PZD_TEST_BUILD_ARGS": str(args_file),
                            "PZD_STAGING_MARKETING_VERSION": "0.0.10",
                            "PZD_STAGING_BUILD_NUMBER": "3",
                            "PZD_AD_UAT_SEED_COMPLETED_GAMES": seed,
                            **(APPROVED if ci else {}),
                        }
                        result = subprocess.run(
                            ["/bin/bash", str(scripts / build.name)],
                            env=env, capture_output=True, text=True,
                        )
                        self.assertEqual(result.returncode, 77, result.stderr)
                        args = args_file.read_text().splitlines()
                        self.assertEqual(args[:5], ["build", "ios", "--release", "--flavor", "staging"])
                        self.assertEqual("--no-codesign" in args, ci)
                        self.assertEqual(args.count("--dart-define=PZD_AD_UAT_SEED_COMPLETED_GAMES=9"), 1 if seed else 0)
                        self.assertIn("--dart-define=PZD_STAGING_DIAGNOSTICS=true", args)
                        self.assertIn("--dart-define=PZD_TEST_ADS=true", args)


if __name__ == "__main__":
    unittest.main()
