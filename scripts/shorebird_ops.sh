#!/usr/bin/env bash
set -euo pipefail

EXPECTED_APP_ID="4b872693-d467-439a-8e17-0ca46a537883"
QA_ONLY_RELEASE="0.220.48+48"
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

validate_release_version() {
  if ! [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$ ]]; then
    echo "Error: release_version '$1' must match X.Y.Z+BUILD." >&2
    exit 1
  fi
}

validate_patch_number() {
  if ! [[ "$1" =~ ^[0-9]+$ ]]; then
    echo "Error: patch_number '$1' must be a positive integer." >&2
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
      validate_release_version "$1"
      echo "=== Patches for $1 ==="
      shorebird patches list --app-id "$EXPECTED_APP_ID" --release-version "$1"
    fi
    ;;
  info)
    require_cmd shorebird
    verify_app_id
    release_version="${1:-}"
    patch_number="${2:-}"
    if [ -z "$release_version" ] || [ -z "$patch_number" ]; then
      echo "Usage: $0 info <release_version> <patch_number>" >&2
      exit 1
    fi
    validate_release_version "$release_version"
    validate_patch_number "$patch_number"
    shorebird patches info \
      --app-id "$EXPECTED_APP_ID" \
      --release-version "$release_version" \
      --patch-number "$patch_number"
    ;;
  runs)
    require_cmd gh
    gh run list -L "${1:-10}"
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
    track_define="${2:-stable}"
    if [ "$artifact" != "apk" ] && [ "$artifact" != "aab" ]; then
      echo "Usage: $0 trigger-release [apk|aab] [stable|staging]" >&2
      exit 1
    fi
    if [ "$track_define" != "stable" ] && [ "$track_define" != "staging" ]; then
      echo "Error: dart_define_track must be 'stable' or 'staging'." >&2
      exit 1
    fi
    gh workflow run shorebird-release.yml \
      -f artifact="$artifact" \
      -f dart_define_track="$track_define" \
      -f confirm_release=true
    ;;
  trigger-staging)
    require_cmd gh
    verify_app_id
    release_version="${1:-}"
    description="${2:-}"
    track_define="${3:-stable}"
    if [ -z "$release_version" ]; then
      echo "Usage: $0 trigger-staging <release_version> [description] [dart_define_track:stable|staging]" >&2
      exit 1
    fi
    validate_release_version "$release_version"
    if [ "$track_define" != "stable" ] && [ "$track_define" != "staging" ]; then
      echo "Error: dart_define_track must be 'stable' or 'staging'." >&2
      exit 1
    fi
    gh workflow run shorebird-patch-staging.yml \
      -f release_version="$release_version" \
      -f track=staging \
      -f dart_define_track="$track_define" \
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
    validate_release_version "$release_version"
    validate_patch_number "$patch_number"
    if [ "$release_version" = "$QA_ONLY_RELEASE" ]; then
      echo "Error: Refusing to promote patch from isolated QA release '$QA_ONLY_RELEASE'." >&2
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
    validate_release_version "$release_version"
    validate_patch_number "$patch_number"
    gh workflow run shorebird-rollback.yml \
      -f release_version="$release_version" \
      -f patch_number="$patch_number" \
      -f confirm_rollback=true
    ;;
  *)
    cat <<EOF
Usage: $0 <command> [args]

Commands:
  doctor                                           Verify Shorebird tooling and app_id
  status [release_version]                         List Shorebird releases (and patches for a release)
  info <release> <patch>                           Show size and details for a specific patch
  runs [limit]                                     List recent GitHub Actions workflow runs
  device                                           Inspect connected Android device and ExaHub package metadata
  trigger-release [apk|aab] [stable|staging]       Trigger cloud Android base release workflow (defaults to stable)
  trigger-staging <release> [desc] [track_define]  Trigger cloud staging patch workflow (never stable)
  promote <release> <patch> [rollout]              Trigger explicit promotion of verified patch to stable
  rollback <release> <patch>                       Trigger explicit rollback of a specific patch
EOF
    ;;
esac
