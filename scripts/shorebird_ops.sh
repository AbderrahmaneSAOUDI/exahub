#!/usr/bin/env bash
set -euo pipefail

EXPECTED_APP_ID="4b872693-d467-439a-8e17-0ca46a537883"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Error: required command '$1' is not installed." >&2
    exit 1
  }
}

verify_app_id() {
  local app_id
  app_id="$(awk '/^app_id:/ {print $2}' shorebird.yaml | tr -d '\r')"
  if [ "$app_id" != "$EXPECTED_APP_ID" ]; then
    echo "Error: shorebird.yaml app_id '$app_id' != expected '$EXPECTED_APP_ID'." >&2
    exit 1
  fi
}

cmd="${1:-help}"
shift || true

case "$cmd" in
  doctor)
    require_cmd shorebird
    verify_app_id
    shorebird doctor
    ;;
  status)
    require_cmd shorebird
    verify_app_id
    echo "=== Releases ==="
    shorebird releases list --app-id "$EXPECTED_APP_ID"
    if [ "${1:-}" != "" ]; then
      echo "=== Patches for $1 ==="
      shorebird patches list --app-id "$EXPECTED_APP_ID" --release-version "$1"
    fi
    ;;
  device)
    require_cmd adb
    adb devices -l
    adb shell dumpsys package com.exahub.exahub 2>/dev/null | grep -E 'versionName|versionCode|firstInstallTime|lastUpdateTime|signatures' || echo "com.exahub.exahub is not currently installed."
    ;;
  trigger-release)
    require_cmd gh
    verify_app_id
    artifact="${1:-apk}"
    if [ "$artifact" != "apk" ] && [ "$artifact" != "aab" ]; then
      echo "Usage: $0 trigger-release [apk|aab]" >&2
      exit 1
    fi
    gh workflow run shorebird-release.yml -f artifact="$artifact" -f confirm_release=true
    ;;
  trigger-staging)
    require_cmd gh
    verify_app_id
    release_version="${1:-}"
    description="${2:-}"
    if [ -z "$release_version" ]; then
      echo "Usage: $0 trigger-staging <release_version> [description]" >&2
      exit 1
    fi
    gh workflow run shorebird-patch-staging.yml \
      -f release_version="$release_version" \
      -f track=staging \
      -f description="$description"
    ;;
  promote)
    require_cmd gh
    verify_app_id
    release_version="${1:-}"
    patch_number="${2:-}"
    rollout="${3:-100}"
    if [ -z "$release_version" ] || [ -z "$patch_number" ]; then
      echo "Usage: $0 promote <release_version> <patch_number> [rollout]" >&2
      exit 1
    fi
    gh workflow run shorebird-promote.yml \
      -f release_version="$release_version" \
      -f patch_number="$patch_number" \
      -f rollout="$rollout" \
      -f confirm_promote=true
    ;;
  rollback)
    require_cmd gh
    verify_app_id
    release_version="${1:-}"
    patch_number="${2:-}"
    if [ -z "$release_version" ] || [ -z "$patch_number" ]; then
      echo "Usage: $0 rollback <release_version> <patch_number>" >&2
      exit 1
    fi
    gh workflow run shorebird-rollback.yml \
      -f release_version="$release_version" \
      -f patch_number="$patch_number" \
      -f confirm_rollback=true
    ;;
  *)
    cat <<EOF
Usage: $0 <command> [args]

Commands:
  doctor                                 Verify Shorebird tooling and app_id
  status [release_version]               List Shorebird releases (and patches for a release)
  device                                 Inspect connected Android device and ExaHub package metadata
  trigger-release [apk|aab]              Trigger cloud Android base release workflow
  trigger-staging <release> [desc]       Trigger cloud staging patch workflow (never stable)
  promote <release> <patch> [rollout]    Trigger explicit promotion of verified patch to stable
  rollback <release> <patch>             Trigger explicit rollback of a specific patch
EOF
    ;;
esac
