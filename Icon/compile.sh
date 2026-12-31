#!/bin/bash
# Compiles AppIcon.icon into Assets.car + AppIcon.icns, in Icon/out.
# Absolute paths: actool hands the work to a shared daemon, which resolves relative paths against
# the folder of whoever opened it first.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
rm -rf "$HERE/out" && mkdir -p "$HERE/out"
xcrun actool "$HERE/AppIcon.icon" --compile "$HERE/out" --platform macosx \
  --minimum-deployment-target 26.0 --app-icon AppIcon \
  --output-partial-info-plist "$HERE/out/partial.plist" >/dev/null
[ -f "$HERE/out/Assets.car" ] || { echo "actool did not produce Assets.car" >&2; exit 1; }
