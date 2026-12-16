#!/bin/bash
# Verify the zipped bytes without ever executing the application.
set -euo pipefail
zip="$1"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
ditto -x -k "$zip" "$work"
app="$work/Hangul no Mac.app"
exe="$app/Contents/MacOS/HangulMac"
plist="$app/Contents/Info.plist"
test -x "$exe"
test -s "$app/Contents/Resources/AppIcon.icns"
test "$(plutil -extract LSUIElement raw "$plist")" = true
test "$(plutil -extract CFBundleExecutable raw "$plist")" = HangulMac
codesign --verify --strict --deep --all-architectures --verbose=2 "$app"
min="$(plutil -extract LSMinimumSystemVersion raw "$plist")"
for arch in arm64 x86_64; do
    lipo "$exe" -verify_arch "$arch"
    test "$(otool -arch "$arch" -l "$exe" | awk '/minos /{print $2}')" = "$min"
    if otool -arch "$arch" -l "$exe" | grep -E 'path /(Users|private|var|opt)/'; then
        echo "Caminho de desenvolvimento no pacote ($arch)" >&2
        exit 1
    fi
    otool -arch "$arch" -L "$exe" > "$work/libraries"
    if tail -n +2 "$work/libraries" | grep -Ev '^[[:space:]]+/(usr/lib|System/Library)/'; then
        echo "Dependência fora do macOS ($arch)" >&2
        exit 1
    fi
    nm -arch "$arch" -u "$exe" > "$work/imports"
    grep -q 'AXUIElementCopyElementAtPosition' "$work/imports"
    grep -q 'AXObserverAddNotification' "$work/imports"
    if grep -E 'CGWindowListCreateImage|CGDisplayCreateImage|CGRequestScreenCaptureAccess|CGEventTapCreate|AXUIElementSetAttributeValue|AXUIElementPerformAction' "$work/imports" ||
       grep -E 'ScreenCaptureKit|Vision.framework|AVFoundation.framework' "$work/libraries"; then
        echo "API fora do escopo ($arch)" >&2
        exit 1
    fi
done
echo "Pacote verificado sem execução. macOS $min+, arm64 e x86_64."
