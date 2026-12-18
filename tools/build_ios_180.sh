#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
grep -Fx 'version: 1.8.0+10800' pubspec.yaml
plugin=packages/olib_api_plugin
for file in pubspec.yaml lib/olib_api_plugin.dart; do
  if [[ ! -s "$plugin/$file" ]]; then
    echo "Missing Dart package file: $plugin/$file. Android .so files cannot replace Dart source." >&2
    exit 66
  fi
done
if [[ "${1:-}" != "--package-only" ]]; then
  flutter --version
  xcodebuild -version
  flutter config --enable-swift-package-manager
  flutter pub get
  flutter test -r expanded test/utils/library_protocol_test.dart test/utils/zlibrary_sort_test.dart test/utils/compat_download_test.dart
  if [[ "${1:-}" == "--prepare-only" ]]; then exit 0; fi
  flutter build ios --release --no-codesign
fi
app=build/ios/iphoneos/Runner.app
test -s "$app/Runner"
lipo "$app/Runner" -verify_arch arm64
lipo "$app/Frameworks/App.framework/App" -verify_arch arm64
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Info.plist")" = 1.8.0
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Info.plist")" = 10800
mkdir -p build/ipa
stage=$(mktemp -d "$PWD/build/ipa/stage.XXXXXX")
mkdir "$stage/Payload"
ditto "$app" "$stage/Payload/Runner.app"
ipa=olib-v1.8.0-unsigned.ipa
(cd "$stage" && zip -qry "$ipa" Payload && unzip -tq "$ipa")
mv "$stage/$ipa" build/ipa/
(cd build/ipa && shasum -a 256 "$ipa" > SHA256SUMS.txt)
