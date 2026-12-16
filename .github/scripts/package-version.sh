#!/usr/bin/env bash
# Prints the package version, after checking that pubspec.yaml, the podspec
# and the first heading of CHANGELOG.md all give the same version.
set -euo pipefail

pubspec_version="$(sed -n 's/^version:[[:space:]]*\([^[:space:]+]*\).*/\1/p' pubspec.yaml)"
podspec_version="$(sed -n "s/^[[:space:]]*s\.version[[:space:]]*=[[:space:]]*'\([^']*\)'.*/\1/p" ios/hyper_webview_flutter.podspec)"
changelog_version="$(sed -n 's/^##[[:space:]]*\([^[:space:]]*\).*/\1/p' CHANGELOG.md | head -n 1)"

if [[ ! "$pubspec_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "::error file=pubspec.yaml::Expected a version like 1.2.3 in pubspec.yaml, found '${pubspec_version}'." >&2
  exit 1
fi

status=0
if [[ "$podspec_version" != "$pubspec_version" ]]; then
  echo "::error file=ios/hyper_webview_flutter.podspec::s.version is '${podspec_version}', but pubspec.yaml has ${pubspec_version}." >&2
  status=1
fi
if [[ "$changelog_version" != "$pubspec_version" ]]; then
  echo "::error file=CHANGELOG.md::The first heading is '## ${changelog_version}', but pubspec.yaml has ${pubspec_version}." >&2
  status=1
fi
if [[ "$status" -ne 0 ]]; then
  exit "$status"
fi

echo "$pubspec_version"
