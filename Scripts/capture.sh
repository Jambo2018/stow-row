#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build --configuration release
dir=$(swift build --configuration release --show-bin-path)
xcrun swiftc -parse-as-library -I "$dir" "$dir/StowRowCore.o" \
    Scripts/Capture.swift Sources/StowRow/PanelModel.swift Sources/StowRow/SettingsView.swift \
    Sources/StowRow/SettingsApplicationGrid.swift Sources/StowRow/StatusItemIcon.swift \
    Sources/StowRow/UpdateChecker.swift -o .build/stowrow-capture
.build/stowrow-capture
