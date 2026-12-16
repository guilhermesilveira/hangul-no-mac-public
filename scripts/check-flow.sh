#!/bin/bash
# Exercise real timers and the production coordinator with boundary doubles.
# No HangulMac main.swift, AppKit panels, live AX requests or preferences.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh
mkdir -p .build
work="$(mktemp -d "$PWD/.build/flow.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
flags=(-swift-version 5 -sdk "$sdk" -target "$(uname -m)-apple-macosx13.0" -whole-module-optimization)
swiftc "${flags[@]}" -parse-as-library -module-name HangulCore -emit-object -emit-module \
    -emit-module-path "$work/HangulCore.swiftmodule" -o "$work/HangulCore.o" Sources/HangulCore/*.swift
swiftc "${flags[@]}" -I "$work" "$work/HangulCore.o" \
    Sources/HangulMac/{Coach,Labels,Inspection,Translations,Preferences,MacModels}.swift \
    Tests/WindowFlow/*.swift -o "$work/WindowFlow"
"$work/WindowFlow"
