#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || ! -x "$1/canokey-console" ]]; then
  echo "Usage: bash $0 <Flutter Linux release bundle directory>" >&2
  exit 1
fi

bundle_dir="$(realpath "$1")"
packaging_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
project_dir="$(cd -- "$packaging_dir/../../.." && pwd)"
output_dir="$project_dir/build/flatpak"
app_id=org.canokeys.console
runtime_repo=https://dl.flathub.org/repo/flathub.flatpakrepo
arch="$(flatpak --default-arch)"
version="$(sed -n 's/^version: \([^+]*\).*/\1/p' "$project_dir/pubspec.yaml")"

mkdir -p "$output_dir"
staging_dir="$(mktemp -d "$output_dir/staging.XXXXXX")"
trap 'rm -rf -- "$staging_dir"' EXIT

cp -a "$bundle_dir" "$staging_dir/bundle"
cp "$packaging_dir/$app_id.yml" "$packaging_dir/$app_id.desktop" \
  "$packaging_dir/$app_id.metainfo.xml" "$packaging_dir/install-bundle.sh" \
  "$project_dir/LICENSE" "$staging_dir/"
cp "$packaging_dir/canokey-console-bundle.yml" "$staging_dir/canokey-console.yml"
cp "$project_dir/macos/Runner/Assets.xcassets/AppIcon.appiconset/icon-256.png" "$staging_dir/"

cd "$staging_dir"
desktop-file-validate "$app_id.desktop"
appstreamcli validate --no-net "$app_id.metainfo.xml"
flatpak remote-add --user --if-not-exists flathub "$runtime_repo"
flatpak-builder --user --install-deps-from=flathub --disable-rofiles-fuse --repo=repo \
  app "$app_id.yml"
flatpak build-bundle --runtime-repo="$runtime_repo" repo \
  "$output_dir/canokey-console-$version-$arch.flatpak" "$app_id" stable
