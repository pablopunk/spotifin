#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
version="${VERSION:?Missing VERSION}"
version="${version#v}"
build_number="${BUILD_NUMBER:?Missing BUILD_NUMBER}"
architecture="${ARCHITECTURE:?Missing ARCHITECTURE}"
flutter_architecture="${FLUTTER_ARCHITECTURE:?Missing FLUTTER_ARCHITECTURE}"
bundle="$root/build/linux/$flutter_architecture/release/bundle"
workspace="$(mktemp -d)"
output="$workspace/Spotifin-$version-linux-$architecture.AppImage"
app_dir="$workspace/Spotifin.AppDir"
appimagetool="$workspace/appimagetool.AppImage"
# Keep the download URL and checksums tied to a numbered release: continuous
# assets are replaced upstream and invalidate otherwise-correct pinned hashes.
appimagetool_release="1.9.1"
libmpv_release="20260810"
libmpv_archive="$workspace/libmpv_$architecture.zip"

cleanup() {
  rm -rf "$workspace"
}
trap cleanup EXIT

cd "$root"
flutter build linux \
  --release \
  --build-name "$version" \
  --build-number "$build_number" \
  --dart-define=SPOTIFIN_DOWNTIFY=true

mkdir -p "$app_dir/usr/bin" "$app_dir/usr/share/icons/hicolor/512x512/apps" "$root/dist"
cp -a "$bundle/." "$app_dir/usr/bin/"
# media_kit loads libmpv at runtime. Flutter's runtime searches $ORIGIN/lib
# before the system library cache, so shipping libmpv.so.2 here lets the
# AppImage play audio on systems without mpv installed.
curl --fail --location --retry 3 \
  "https://github.com/Predidit/libmpv-linux-build/releases/download/$libmpv_release/libmpv_$architecture.zip" \
  --output "$libmpv_archive"
case "$architecture" in
  x86_64) libmpv_sha256="45922100e5240bf69a72fa2ae140d5b54e1ed03993a8a3746dc798e3ae8ad6e4" ;;
  aarch64) libmpv_sha256="da0609556e2864dbe828102972edea96173a4be1ad1427a7493942dccb039b9f" ;;
  *) echo "Unsupported architecture: $architecture" >&2; exit 1 ;;
esac
echo "$libmpv_sha256  $libmpv_archive" | sha256sum -c - >/dev/null
unzip -o -q "$libmpv_archive" -d "$app_dir/usr/bin/lib"
cp "$root/linux/icons/spotifin.png" "$app_dir/usr/share/icons/hicolor/512x512/apps/spotifin.png"
ln -s usr/share/icons/hicolor/512x512/apps/spotifin.png "$app_dir/spotifin.png"

cat > "$app_dir/AppRun" <<'EOF'
#!/usr/bin/env bash
set -e
app_dir="$(dirname "$(readlink -f "$0")")"
exec "$app_dir/usr/bin/spotifin" "$@"
EOF
chmod +x "$app_dir/AppRun"

cat > "$app_dir/spotifin.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Spotifin
Comment=Jellyfin music player
Exec=spotifin
Icon=spotifin
StartupWMClass=com.pablopunk.spotifin
Categories=AudioVideo;Audio;Player;
Terminal=false
X-AppImage-Version=$version
EOF

curl --fail --location --retry 3 \
  "https://github.com/AppImage/appimagetool/releases/download/$appimagetool_release/appimagetool-$architecture.AppImage" \
  --output "$appimagetool"

case "$architecture" in
  x86_64) expected_sha256="ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0" ;;
  aarch64) expected_sha256="f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158" ;;
  *) echo "Unsupported architecture: $architecture" >&2; exit 1 ;;
esac
echo "$expected_sha256  $appimagetool" | sha256sum -c - >/dev/null

chmod +x "$appimagetool"
update_info="gh-releases-zsync|pablopunk|spotifin|latest|Spotifin-*-linux-$architecture.AppImage.zsync"
# zsyncmake writes its sidecar to the current directory.
cd "$workspace"
ARCH="$architecture" "$appimagetool" --appimage-extract-and-run --no-appstream \
  --updateinformation "$update_info" "$app_dir" "$output"
chmod +x "$output"

if [[ ! -s "$output.zsync" || "$("$output" --appimage-updateinformation)" != "$update_info" ]]; then
  echo "Missing AppImage update metadata for $architecture" >&2
  exit 1
fi
mv "$output" "$output.zsync" "$root/dist/"
