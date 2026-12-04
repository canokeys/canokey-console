#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || ! -x "$1/canokey-console" || ! -d "$1/lib" || ! -d "$1/data" ]]; then
  echo "Usage: bash $0 <Flutter Linux release bundle directory>" >&2
  exit 1
fi

bundle_dir="$(realpath -- "$1")"
packaging_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
project_dir="$(cd -- "$packaging_dir/../../.." && pwd)"
output_dir="$project_dir/build/appimage"
app_id=org.canokeys.console
version="$(sed -n 's/^version: \([^+]*\).*/\1/p' "$project_dir/pubspec.yaml")"
arch="$(uname -m)"

case "$arch" in
  x86_64)
    tool_sha256=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
    runtime_sha256=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
    ;;
  aarch64)
    tool_sha256=f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158
    runtime_sha256=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444
    ;;
  *) echo "Unsupported AppImage architecture: $arch" >&2; exit 1 ;;
esac

mkdir -p "$output_dir"
staging_dir="$(mktemp -d "$output_dir/staging.XXXXXX")"
trap 'rm -rf -- "$staging_dir"' EXIT
app_dir="$staging_dir/CanoKeyConsole.AppDir"
mkdir -p "$app_dir/usr/bin"
cp -a "$bundle_dir/." "$app_dir/usr/bin/"
install -m755 "$packaging_dir/AppRun" "$app_dir/AppRun"
install -m644 "$packaging_dir/../flatpak/$app_id.desktop" "$app_dir/$app_id.desktop"
install -Dm644 "$packaging_dir/../flatpak/$app_id.metainfo.xml" \
  "$app_dir/usr/share/metainfo/$app_id.metainfo.xml"
install -m644 "$project_dir/macos/Runner/Assets.xcassets/AppIcon.appiconset/icon-256.png" "$app_dir/$app_id.png"
install -Dm644 "$project_dir/LICENSE" "$app_dir/usr/share/licenses/$app_id/LICENSE"
appstreamcli validate --no-net "$app_dir/usr/share/metainfo/$app_id.metainfo.xml"

cd "$staging_dir"
curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-$arch.AppImage" -o appimagetool
curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$arch" -o runtime
printf '%s  %s\n' "$tool_sha256" appimagetool "$runtime_sha256" runtime | sha256sum --check
chmod +x appimagetool

artifact="canokey-console-$version-$arch.AppImage"
ARCH="$arch" APPIMAGE_EXTRACT_AND_RUN=1 ./appimagetool --no-appstream --runtime-file runtime "$app_dir" "$artifact"
mv -f -- "$artifact" "$output_dir/$artifact"
