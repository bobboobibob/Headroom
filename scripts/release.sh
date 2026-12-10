#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
version=${1:-$(awk -F '"' '/MARKETING_VERSION:/ { print $2; exit }' project.yml)}
if [[ ! "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]]; then
    print -u2 'Expected a version such as 1.0.0'
    exit 64
fi
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
name="Headroom-v${version}-arm64"
signing=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=)
if [[ -n ${HEADROOM_XCCONFIG:-} ]]; then
    signing=(-xcconfig "$HEADROOM_XCCONFIG")
fi
xcodegen generate
xcodebuild -quiet -project Headroom.xcodeproj -scheme Headroom -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath build/release \
    "${signing[@]}" ARCHS=arm64 MARKETING_VERSION="$version" \
    GCC_GENERATE_DEBUGGING_SYMBOLS=NO DEBUG_INFORMATION_FORMAT=dwarf "OTHER_CFLAGS=\$(inherited) -ffile-prefix-map=\"$PWD\"=." build
app="build/release/Build/Products/Release/Headroom.app"
codesign --verify --deep --strict "$app"
if [[ -z ${HEADROOM_XCCONFIG:-} ]]; then
    codesign -dv "$app" 2>&1 | grep -Fx 'Signature=adhoc'
fi
[[ "$(lipo -archs "$app/Contents/MacOS/Headroom")" == arm64 ]]
mkdir -p "$stage/image" "$stage/output" dist
ditto --noextattr --noqtn "$app" "$stage/image/Headroom.app"
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$stage/image/Headroom.app" "$stage/output/$name.zip"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -volname Headroom -srcfolder "$stage/image" -ov -format UDZO "$stage/output/$name.dmg"
(cd "$stage/output" && shasum -a 256 "$name.dmg" "$name.zip" > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
mv "$stage/output/$name.dmg" "$stage/output/$name.zip" "$stage/output/SHA256SUMS.txt" dist/
cat dist/SHA256SUMS.txt
