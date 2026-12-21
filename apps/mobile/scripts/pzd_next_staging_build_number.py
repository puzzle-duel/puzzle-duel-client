#!/usr/bin/env python3
"""Allocate the next monotonic staging build number from Firebase App Distribution.

The next number is always max(existing Firebase buildVersion) + 1.
Marketing version changes do not reset the counter. Query failures fail closed.
Secrets, tokens and service-account JSON are never printed.
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

FIREBASE_PROJECT_NUMBER = "450107669068"
TOKEN_URL = "https://oauth2.googleapis.com/token"
RELEASES_URL = (
    "https://firebaseappdistribution.googleapis.com/v1/projects/"
    f"{FIREBASE_PROJECT_NUMBER}/apps/{{app_id}}/releases"
)


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def parse_build_version(raw: object) -> int | None:
    if raw is None:
        return None
    text = str(raw).strip()
    if not text:
        return None
    head = text.split(".", 1)[0]
    if not head.isdigit():
        raise SystemExit(f"non-integer Firebase buildVersion: {text}")
    return int(head)


def max_build_from_releases(releases: list[dict]) -> int:
    highest = 0
    for release in releases:
        parsed = parse_build_version(release.get("buildVersion"))
        if parsed is not None and parsed > highest:
            highest = parsed
    return highest


def next_build_number(releases: list[dict]) -> int:
    highest = max_build_from_releases(releases)
    nxt = highest + 1
    if nxt <= highest:
        raise SystemExit("refusing non-monotonic staging build number")
    return nxt


def load_releases_json(path: pathlib.Path) -> list[dict]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    if isinstance(payload, list):
        return payload
    releases = payload.get("releases") or []
    if not isinstance(releases, list):
        raise SystemExit("releases JSON is invalid")
    return releases


def sign_service_account_jwt(credentials_path: pathlib.Path) -> str:
    credentials = json.loads(credentials_path.read_text(encoding="utf-8"))
    email = credentials.get("client_email")
    private_key = credentials.get("private_key")
    if not email or not private_key:
        raise SystemExit("Firebase service account JSON is missing client_email or private_key")
    now = int(time.time())
    header = b64url(json.dumps({"alg": "RS256", "typ": "JWT"}, separators=(",", ":")).encode())
    claim = b64url(
        json.dumps(
            {
                "iss": email,
                "scope": "https://www.googleapis.com/auth/cloud-platform",
                "aud": TOKEN_URL,
                "iat": now,
                "exp": now + 3600,
            },
            separators=(",", ":"),
        ).encode()
    )
    signing_input = f"{header}.{claim}".encode()
    with tempfile.NamedTemporaryFile("w", delete=False) as handle:
        handle.write(private_key)
        key_path = handle.name
    try:
        os.chmod(key_path, 0o600)
        signature = subprocess.check_output(
            ["openssl", "dgst", "-sha256", "-sign", key_path],
            input=signing_input,
        )
    finally:
        os.remove(key_path)
    return f"{header}.{claim}.{b64url(signature)}"


def access_token(credentials_path: pathlib.Path) -> str:
    assertion = sign_service_account_jwt(credentials_path)
    body = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        }
    ).encode()
    request = urllib.request.Request(
        TOKEN_URL,
        data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            payload = json.loads(response.read().decode())
    except urllib.error.HTTPError as error:
        raise SystemExit(f"Firebase token exchange failed HTTP {error.code}") from error
    token = payload.get("access_token")
    if not token:
        raise SystemExit("Firebase token exchange returned no access_token")
    return token


def list_firebase_releases(app_id: str, token: str) -> list[dict]:
    encoded_app = urllib.parse.quote(app_id, safe="")
    releases: list[dict] = []
    page_token = ""
    while True:
        query = {"pageSize": "100"}
        if page_token:
            query["pageToken"] = page_token
        url = RELEASES_URL.format(app_id=encoded_app) + "?" + urllib.parse.urlencode(query)
        request = urllib.request.Request(
            url,
            headers={"Authorization": f"Bearer {token}"},
            method="GET",
        )
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                payload = json.loads(response.read().decode())
        except urllib.error.HTTPError as error:
            raise SystemExit(f"Firebase release listing failed HTTP {error.code}") from error
        page = payload.get("releases") or []
        if not isinstance(page, list):
            raise SystemExit("Firebase release listing returned an invalid payload")
        releases.extend(page)
        page_token = payload.get("nextPageToken") or ""
        if not page_token:
            return releases


def resolve_credentials_path() -> pathlib.Path:
    raw = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
    if not raw:
        raise SystemExit("GOOGLE_APPLICATION_CREDENTIALS is required to allocate a staging build number")
    path = pathlib.Path(raw)
    if not path.is_file() or path.stat().st_size == 0:
        raise SystemExit("Firebase service account credentials file is missing")
    return path


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", required=True, help="Firebase App ID")
    parser.add_argument("--releases-json", help="Offline fixture for tests")
    parser.add_argument("--expect-greater-than", type=int, default=None)
    args = parser.parse_args(argv[1:])

    if args.releases_json:
        releases = load_releases_json(pathlib.Path(args.releases_json))
    else:
        token = access_token(resolve_credentials_path())
        releases = list_firebase_releases(args.app, token)

    highest = max_build_from_releases(releases)
    nxt = next_build_number(releases)
    if args.expect_greater_than is not None and nxt <= args.expect_greater_than:
        raise SystemExit("allocated build number is not greater than the required floor")
    print(nxt)
    print(f"firebase_max_build={highest}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
