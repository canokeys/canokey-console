# Mobile prerelease checklist

For Google Play-signed APK downloads and Xiaomi submission, see
[Xiaomi release automation](xiaomi-release.md).

Before building, check the build number after `+` in [pubspec.yaml](../pubspec.yaml)
against App Store Connect and Google Play Console. Increment it if already used.

## Prerequisites

- Flutter 3.50.4 and Rust 1.98.1.
- Python 3 with fonttools (`python3 -m pip install fonttools==4.63.0`; the
  version is pinned so the generated font files are byte-for-byte
  reproducible) for generating the bundled CJK font subsets.
- Ruby dependencies installed with `bundle install`.
- Android release keystore configured in `android/key.properties`.
- An Apple Distribution certificate and App Store provisioning profile, or an
  authenticated Xcode account with automatic signing access.
- App Store Connect API key JSON for non-interactive TestFlight uploads.
- Google Play service-account JSON with release access.

## Verification

From the repository root:

```sh
flutter pub get
python3 tool/subset_cjk_font.py
RUSTUP_TOOLCHAIN=1.98.1 flutter_rust_bridge_codegen generate
rustup run 1.98.1 cargo test --manifest-path rust/Cargo.toml
rustup run 1.98.1 cargo build --manifest-path rust/Cargo.toml --release --locked
FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR="$PWD/rust/target/release/" flutter test --no-pub
dart analyze
flutter build ios --release --no-codesign \
  --dart-define=BUILD_COMMIT="$(git rev-parse HEAD)" \
  --dart-define=BUILD_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
flutter build appbundle --release \
  --dart-define=BUILD_COMMIT="$(git rev-parse HEAD)" \
  --dart-define=BUILD_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
```

The `BUILD_COMMIT`/`BUILD_TIME` dart-defines are shown in the About dialog;
CI and the fastlane lanes inject them automatically.

Test NFC and CCID workflows on physical iOS and Android devices. Check that
vibration starts only after a tag is detected, stays continuous while reading
and stops on completion, tag loss, PIN entry or backgrounding. On Android,
include a read lasting over two seconds. Check that vibration continues past
one second and that removing the card as soon as vibration stops leaves the
full result available. Verify that system touch feedback controls vibration
independently of NFC audio. Test each sound and the silent option.

## Build prerelease artifacts

```sh
(cd ios && bundle exec fastlane ios build_testflight)
(cd android && bundle exec fastlane android build_internal)
```

The artifacts are written to `dist/ios/CanoKey-Console.ipa` and
`dist/android/CanoKey-Console.aab`.

For a manual TestFlight submission, open Apple Transporter and add
`dist/ios/CanoKey-Console.ipa`.

## Upload explicitly

The build lanes never upload. Run the upload lanes only after reviewing the
artifacts and localized release notes:

```sh
(cd ios && APP_STORE_CONNECT_API_KEY_PATH=/absolute/path/to/api-key.json \
  bundle exec fastlane ios upload_testflight)

(cd android && GOOGLE_PLAY_JSON_KEY=/absolute/path/to/service-account.json \
  bundle exec fastlane android upload_internal)
```

The Google Play lane creates a draft internal release by default. Set
`GOOGLE_PLAY_RELEASE_STATUS=completed` to expose it to internal testers.
