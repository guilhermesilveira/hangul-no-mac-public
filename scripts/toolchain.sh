#!/bin/bash
# Sourced in the build subprocess only. Prefer the tested toolchain if it
# already exists. Never install or switch the system's developer tools.
pin="$(cat .swift-version)"
tools="${SWIFTLY_TOOLCHAINS_DIR:-$HOME/Library/Developer/Toolchains}/swift-$pin-RELEASE.xctoolchain/usr/bin"
if [[ -z "${TOOLCHAINS:-}" && -x "$tools/swiftc" && -x "$tools/swift" ]]; then
    export PATH="$tools:$PATH"
    matching=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
    if [[ -z "${SDKROOT:-}" && -d "$matching" ]]; then
        export SDKROOT="$matching"
    fi
fi
