#!/usr/bin/env bash
# Staging CI signing is allowed only for an explicitly owner-approved first
# distribution attempt on the release branch. League has no feature switch.
set -euo pipefail
# Local signed iPhone install remains supported.
if [ "${PZD_IOS_CI_SIGNING:-0}" != "1" ] && [ "${GITHUB_ACTIONS:-false}" != "true" ]; then
  exit 0
fi
if [ "${PZD_IOS_CI_SIGNING:-0}" != "1" ] ||
   [ "${GITHUB_ACTIONS:-false}" != "true" ] ||
   [ "${GITHUB_EVENT_NAME:-}" != "workflow_dispatch" ] ||
   [ "${GITHUB_RUN_ATTEMPT:-}" != "1" ] ||
   [ "${PZD_OWNER_DISTRIBUTE:-0}" != "1" ] ||
   [ "${GITHUB_REF:-}" != "refs/heads/version/0.0.10" ] ||
   [ "${GITHUB_WORKFLOW_REF:-}" != "puzzle-duel/puzzle-duel-client/.github/workflows/ios-firebase-staging.yml@refs/heads/version/0.0.10" ] ||
   [ "${PZD_FIREBASE_TESTER_GROUP:-}" != "internal-testers" ]; then
  echo "refusing CI signing without approved staging dispatch" >&2
  exit 2
fi
