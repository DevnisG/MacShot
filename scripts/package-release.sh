set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$root"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

verify_app() {
    local app="$1" resources metadata intent language table
    codesign --verify --deep --strict "$app"
    resources="$app/Contents/Resources"
    metadata="$resources/Metadata.appintents/extract.actionsdata"
    [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == com.devnis.macshot ]]
    [[ "$(lipo -archs "$app/Contents/MacOS/MacShot")" == arm64 ]]
    for intent in CaptureScreenIntent CaptureRegionIntent; do
        plutil -extract "actions.$intent.identifier" raw -o - "$metadata" | grep -qx "$intent"
    done
    for language in es en; do
        for table in AppShortcuts Localizable InfoPlist; do
            plutil -lint "$resources/$language.lproj/$table.strings"
        done
    done
    test -s "$resources/LICENSE"
    test -s "$resources/Octicons-LICENSE.txt"
}

render_cask() {
    local archive="$1" version identifier digest
    version="$(unzip -p "$archive" MacShot.app/Contents/Info.plist | plutil -extract CFBundleShortVersionString raw -)"
    identifier="$(unzip -p "$archive" MacShot.app/Contents/Info.plist | plutil -extract CFBundleIdentifier raw -)"
    [[ "$identifier" == com.devnis.macshot && "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
    [[ "$(basename "$archive")" == "MacShot-$version-arm64.zip" ]] || exit 2
    digest="$(shasum -a 256 "$archive" | awk '{print $1}')"
    [[ "$digest" =~ ^[a-f0-9]{64}$ ]] || exit 2
    cat <<CASK
cask "macshot" do
  version "$version"
  sha256 "$digest"

  url "https://github.com/DevnisG/MacShot/releases/download/v#{version}/MacShot-#{version}-arm64.zip"
  name "MacShot"
  desc "Menu bar screenshot capture and annotation tool"
  homepage "https://github.com/DevnisG/MacShot"

  depends_on arch: :arm64
  depends_on macos: :sequoia

  app "MacShot.app"

  uninstall quit: "com.devnis.macshot"

  zap trash: [
    "~/Library/Caches/com.devnis.macshot",
    "~/Library/Preferences/com.devnis.macshot.plist",
    "~/Library/Saved Application State/com.devnis.macshot.savedState",
  ]

  caveats <<~EOS
    Requires macOS 15.2 or later. Allow Screen Recording for MacShot in System Settings.
    Requiere macOS 15.2 o posterior. Autorizá la grabación de pantalla en Ajustes del Sistema.
  EOS
end
CASK
}

mode="${1:-}"
case "$mode" in
    --local|--test-cask)
        work=$(mktemp -d "$root/.release.XXXXXX")
        ;;
    *)
        output="${1:?Choose a new absolute directory outside the repository}"
        identity="${MACSHOT_SIGNING_IDENTITY:?Set a Developer ID Application signing identity}"
        profile="${MACSHOT_NOTARY_PROFILE:?Set the notarytool keychain profile}"
        [[ "$identity" == "Developer ID Application:"* && -n "$profile" ]] || exit 2
        [[ "$output" == /* && ! -e "$output" && ! -L "$output" ]] || exit 2
        parent="$(cd "$(dirname "$output")" && pwd -P)"
        case "$parent/" in "$root/"*) echo "Choose an output directory outside this project" >&2; exit 2 ;; esac
        output="$parent/$(basename "$output")"
        mkdir "$output"
        work=$(mktemp -d "$output/.build.XXXXXX")
        ;;
esac

cleanup() {
    rm -rf "$work"
    if [[ -n "${stage:-}" && ! -e "$stage/previous" ]]; then rm -rf "$stage"; fi
}
stage=""
trap cleanup EXIT

if [[ "$mode" == --test-cask ]]; then
    verify_app dist/MacShot.app
    export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_FROM_API=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_CACHE="$work/cache" HOMEBREW_LOGS="$work/logs"
    version=$(plutil -extract CFBundleShortVersionString raw dist/MacShot.app/Contents/Info.plist)
    archive="$work/MacShot-$version-arm64.zip"
    ditto -c -k --keepParent dist/MacShot.app "$archive"
    render_cask "$archive" > "$work/macshot.rb"
    ruby -c "$work/macshot.rb"
    export HOMEBREW_DEVELOPER=1
    cd "$work"
    brew ruby -e '
    require "cask/cask_loader"
    require "digest"
    cask = Cask::CaskLoader.from_content(File.read("macshot.rb"))
    archive = Dir["*.zip"].first
    abort unless cask.token == "macshot" && cask.sha256.to_s == Digest::SHA256.file(archive).hexdigest
    abort unless cask.url.to_s.end_with?("/v#{cask.version}/#{File.basename(archive)}")
    puts "PASS: #{cask.token} #{cask.version} #{cask.url}"
    '
    exit 0
fi

xcodebuild -project "$root/MacShot.xcodeproj" -scheme MacShot -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath "$work" CODE_SIGNING_ALLOWED=NO build
app="$work/Build/Products/Release/MacShot.app"

if [[ "$mode" == --local ]]; then
    mkdir -p dist
    identity="${MACSHOT_SIGN_IDENTITY:-Apple Development}"
    stage=$(mktemp -d "$PWD/dist/.stage.XXXXXX")
    ditto "$app" "$stage/MacShot.app"
    codesign --force --options runtime --sign "$identity" --timestamp=none "$stage/MacShot.app"
    if [[ "$identity" == "-" ]]; then
        echo "Firma ad hoc. Los atajos de Siri pueden fallar con LinkDaemon.ProcessRegistry.Errors 0." >&2
    else
        codesign -dv "$stage/MacShot.app" 2>&1 | grep -E '^TeamIdentifier=[[:alnum:]]+$' >/dev/null
    fi
    verify_app "$stage/MacShot.app"
    if [[ -d dist/MacShot.app ]]; then
        mv dist/MacShot.app "$stage/previous"
    fi
    if ! mv "$stage/MacShot.app" dist/MacShot.app; then
        [[ ! -d "$stage/previous" ]] || mv "$stage/previous" dist/MacShot.app
        exit 1
    fi
    rm -rf "$stage/previous"
    file dist/MacShot.app/Contents/MacOS/MacShot
    du -sh dist/MacShot.app
    exit 0
fi

codesign --force --options runtime --timestamp --sign "$identity" "$app"
verify_app "$app"
ditto -c -k --keepParent "$app" "$work/submit.zip"
xcrun notarytool submit "$work/submit.zip" --keychain-profile "$profile" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute "$app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
name="MacShot-$version-arm64.zip"
ditto -c -k --keepParent "$app" "$work/$name"
render_cask "$work/$name" > "$work/macshot.rb"
mkdir "$output/Casks"
mv "$work/macshot.rb" "$output/Casks/macshot.rb"
mv "$work/$name" "$output/$name"
(cd "$output" && shasum -a 256 "$name" > "$name.sha256")
