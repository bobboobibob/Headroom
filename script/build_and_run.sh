#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
mode=${1:-run}
config=Debug
case "$mode" in
  --release) config=Release ;;
  run|--verify|--logs|--telemetry|--debug) ;;
  *) exit 64 ;;
esac
xcodegen generate
xcconfig_args=()
if [[ -f "$PWD/LocalSigning.xcconfig" ]]; then
    xcconfig_args=(-xcconfig "$PWD/LocalSigning.xcconfig")
fi
xcodebuild "${xcconfig_args[@]}" -quiet -destination "platform=macOS,arch=arm64" -project Headroom.xcodeproj -scheme Headroom -configuration "$config" -derivedDataPath build -jobs 2 build
app="$PWD/build/Build/Products/$config/Headroom.app"
pkill -x Headroom || true
if [[ "$mode" == --debug ]]; then exec lldb "$app/Contents/MacOS/Headroom"; fi
if [[ "$mode" == --telemetry || "$mode" == --logs ]]; then
    predicate='process == "Headroom"'
    [[ "$mode" == --telemetry ]] && predicate='subsystem == "com.alcolife.headroom"'
    /usr/bin/log stream --style compact --level info --predicate "$predicate" &
    stream=$!
    trap 'kill "$stream" 2>/dev/null || true' EXIT
    trap 'exit 0' INT TERM
    sleep 0.3
    open -n "$app"
    wait "$stream"
    exit
fi
open -n "$app"
case "$mode" in
  --verify) sleep 1; pgrep -x Headroom ;;
esac
