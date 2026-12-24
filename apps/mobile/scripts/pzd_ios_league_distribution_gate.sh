#!/usr/bin/env bash
# PZD-71: permit league-enabled CI signing only for the dedicated, explicitly
# owner-approved iOS staging workflow on the current 0.0.10 release branch.
set -euo pipefail
case "${PZD_ADAPTIVE_LEAGUE_ENABLED:-false}" in
  false) exit 0 ;;
  true) ;;
  *) echo "invalid PZD_ADAPTIVE_LEAGUE_ENABLED" >&2; exit 2 ;;
esac
# Preserve the documented local iPhone UAT opt-in.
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
  echo "refusing PZD_ADAPTIVE_LEAGUE_ENABLED during CI signing without approved staging dispatch" >&2
  exit 2
fi
