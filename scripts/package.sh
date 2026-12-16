#!/bin/bash
# Produce an offline, universal app. Never launch, install or change TCC here.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh
mkdir -p .build dist
work="$(mktemp -d "$PWD/.build/package.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
name="Hangul no Mac.app"
app="$work/$name"
exe="$app/Contents/MacOS/HangulMac"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
minimum="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/Info.plist)"
artifact="Hangul-no-Mac-$version-universal.zip"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/AppIcon.iconset"
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"

# swiftc also works with standalone Command Line Tools. No SwiftPM plug-ins
# or network resolution are required to build the release.
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
for arch in arm64 x86_64; do
    echo "Compilando $arch para macOS $minimum ou posterior"
    tmp="$work/$arch"
    mkdir -p "$tmp"
    args=(-swift-version 5 -sdk "$sdk" -target "$arch-apple-macosx$minimum" -O -whole-module-optimization)
    swiftc "${args[@]}" -parse-as-library -module-name HangulCore -emit-object \
        -emit-module -emit-module-path "$tmp/HangulCore.swiftmodule" \
        -o "$tmp/HangulCore.o" Sources/HangulCore/*.swift
    swiftc "${args[@]}" -module-name HangulMac -I "$tmp" "$tmp/HangulCore.o" \
        Sources/HangulMac/*.swift -Xlinker -dead_strip -no-stdlib-rpath -o "$tmp/HangulMac"
done
lipo -create "$work/arm64/HangulMac" "$work/x86_64/HangulMac" -output "$exe"
swift scripts/icon.swift "$work/AppIcon.iconset"
iconutil --convert icns --output "$app/Contents/Resources/AppIcon.icns" "$work/AppIcon.iconset"
codesign --force --sign - --timestamp=none "$app"
ditto -c -k --norsrc --noextattr --keepParent "$app" "$work/$artifact"
./scripts/verify.sh "$work/$artifact"
mv -f "$work/$artifact" "dist/$artifact"
(cd dist && shasum -a 256 "$artifact" > "$artifact.sha256")
echo "$PWD/dist/$artifact"
cat "dist/$artifact.sha256"
