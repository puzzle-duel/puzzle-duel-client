#!/usr/bin/env python3
"""Staging CI signing gate regression; does not build, sign, deploy, or upload."""
import os
import pathlib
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


if __name__ == "__main__":
    unittest.main()
