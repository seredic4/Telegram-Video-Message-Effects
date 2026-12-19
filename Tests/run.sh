#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=Sources/submodules
xcrun swiftc -parse-as-library -emit-module -emit-object -module-name CameraNeo "$src/Camera/CameraNeo/Sources/RoundVideoMaskCatalog.swift" -o "$work/catalog.o" -emit-module-path "$work/CameraNeo.swiftmodule"
xcrun swiftc -I "$work" "$work/catalog.o" "$src/TelegramUI/Components/RoundVideoMaskStore/Sources/RoundVideoMaskStore.swift" Tests/main.swift -o "$work/masks-$(uuidgen)"
"$work"/masks-*
