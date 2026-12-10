#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
xcodegen generate
xcconfig_args=()
if [[ -f "$PWD/LocalSigning.xcconfig" ]]; then
    xcconfig_args=(-xcconfig "$PWD/LocalSigning.xcconfig")
fi
xcodebuild "${xcconfig_args[@]}" -quiet -destination "platform=macOS,arch=arm64" -project Headroom.xcodeproj -scheme Headroom -configuration Release -derivedDataPath build -jobs 2 build
src="$PWD/build/Build/Products/Release/Headroom.app"
codesign --verify --strict --deep "$src"
stage=$(mktemp -d /Applications/.Headroom-install.XXXXXXXX)
trap 'rmdir "$stage" 2>/dev/null || true' EXIT
candidate="$stage/Headroom.app"
ditto "$src" "$candidate"
codesign --verify --strict --deep "$candidate"
pkill -x Headroom || true
/usr/bin/swift - "$candidate" /Applications/Headroom.app <<'SWIFT'
import Foundation
let manager = FileManager.default
let candidate = URL(fileURLWithPath: CommandLine.arguments[1])
let target = URL(fileURLWithPath: CommandLine.arguments[2])
if manager.fileExists(atPath: target.path) {
    _ = try manager.replaceItemAt(target, withItemAt: candidate, options: .usingNewMetadataOnly)
} else {
    try manager.moveItem(at: candidate, to: target)
}
SWIFT
codesign --verify --strict --deep /Applications/Headroom.app
open /Applications/Headroom.app
