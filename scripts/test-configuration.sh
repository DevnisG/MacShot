set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
work=$(mktemp -d "${TMPDIR:-/tmp}/macshot-tests.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/test-modules"
xcrun swiftc -swift-version 5 -target arm64-apple-macos15.2 -module-cache-path "$work/test-modules" \
    MacShot/App/Localization.swift MacShot/App/CaptureSound.swift MacShot/Domain/AnnotationEngine.swift MacShot/Infrastructure/Storage/StorageManager.swift \
    MacShot/Infrastructure/Clipboard/ClipboardManager.swift MacShot/Infrastructure/Capture/CaptureEngine.swift \
    MacShot/App/KeyboardShortcutManager.swift MacShot/Features/Settings/SettingsStore.swift \
    MacShot/Infrastructure/Permissions/PermissionsManager.swift Tests/SmokeTests.swift -o "$work/MacShotSmokeTests"
"$work/MacShotSmokeTests"
