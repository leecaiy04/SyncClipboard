#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
source_dir="$root/upstream"
output="$root/dist-uos20"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$output"
report="$output/verification.txt"
exec > >(tee "$report") 2>&1

cd "$source_dir"
test "$(git rev-parse HEAD)" = "$SOURCE_COMMIT"
tag_commit=$(git ls-remote --exit-code origin refs/tags/v3.3.5 | cut -f1)
test "$tag_commit" = "$SOURCE_COMMIT"
git submodule status --recursive > "$work/submodules"
if grep -q '^[-+U]' "$work/submodules"; then
    cat "$work/submodules"
    exit 1
fi
# The upstream latestFeature policy otherwise selects a newer preinstalled runner SDK.
sed -i 's/"rollForward": "latestFeature"/"rollForward": "disable"/' global.json
printf 'Source: %s\nPackage: %s\nSDK: %s\n' "$SOURCE_COMMIT" "$PACKAGE_VERSION" "$(dotnet --version)"
cat "$work/submodules"
test "$(dotnet --version)" = 10.0.302
git apply --unidiff-zero "$root/packaging/uos20/disable-native-updater.patch"
git apply "$root/packaging/uos20/uos-desktop-fixes.patch"
git apply --unidiff-zero "$root/packaging/uos20/history-settings.patch"

project=src/SyncClipboard.Desktop.Default/SyncClipboard.Desktop.Default.csproj
stage="$work/package"
app_dir="$stage/usr/lib/syncclipboard"
desktop_id=xyz.jericx.desktop.syncclipboard
dotnet restore "$project" -r linux-x64 -p:TargetFramework=net10.0 -p:Platform=x64 -p:Configuration=Release -p:SelfContained=true
dotnet publish "$project" -f net10.0 -r linux-x64 -c Release -p:Platform=x64 --self-contained true --no-restore -o "$app_dir"
test -x "$app_dir/SyncClipboard.Desktop.Default"
test -s "$app_dir/libcoreclr.so"
test -s "$app_dir/libhostfxr.so"

# The UOS package targets DDE on X11 and uses SharpHook's XRecord backend.
rm -- "$app_dir"/libuiohook{,-x11,-wayland,-xrecord}.so
install -m 644 "$root"/native-uos20/libuiohook{,-xrecord}.so "$app_dir/"
install -m 644 "$root"/native-uos20/{libe_sqlite3.so,Magick.Native-Q16-x64.dll.so} "$app_dir/"
rm -- "$app_dir/libcoreclrtraceptprovider.so"
printf 'libuiohook source: %s (XRecord)\n' "$(git -C "$root/libuiohook" rev-parse HEAD)"

mkdir -p "$stage/DEBIAN" "$stage/usr/bin" "$stage/usr/share/applications"
ln -s ../lib/syncclipboard/SyncClipboard.Desktop.Default "$stage/usr/bin/syncclipboard"
install -m755 "$root/packaging/uos20/history-config.py" "$stage/usr/bin/syncclipboard-history"
bash build/SetUpdateSource.sh -m manager -s apt -o "$app_dir" -n syncclipboard
sed -e 's/${APP_FRIENDLY_NAME}/SyncClipboard/g' \
    -e "s/\${APP_ID}/$desktop_id/g" \
    -e 's/${APP_SHORT_SUMMARY}/Clipboard synchronization and history/g' \
    -e 's|${INSTALL_EXEC}|/usr/lib/syncclipboard/SyncClipboard.Desktop.Default|g' \
    -e 's/${DESKTOP_NODISPLAY}/false/g; s/${DESKTOP_INTEGRATE}/false/g; s/${DESKTOP_TERMINAL}/false/g' \
    -e 's/${PRIME_CATEGORY}/Utility;/g; s/${APP_BASE_NAME}/SyncClipboard/g' \
    build/linux/app.desktop > "$stage/usr/share/applications/$desktop_id.desktop"
install -Dm644 "$stage/usr/share/applications/$desktop_id.desktop" "$app_dir/$desktop_id.desktop"
grep -Fxq 'TryExec=/usr/lib/syncclipboard/SyncClipboard.Desktop.Default' "$app_dir/$desktop_id.desktop"
if grep -F '${' "$stage/usr/share/applications/$desktop_id.desktop"; then
    exit 1
fi
install -Dm644 build/linux/icons/icon.svg "$stage/usr/share/icons/hicolor/scalable/apps/$desktop_id.svg"
install -Dm644 build/linux/metainfo.xml "$stage/usr/share/metainfo/$desktop_id.metainfo.xml"
install -Dm644 LICENSE "$stage/usr/share/doc/syncclipboard/copyright"
cp -a LICENSES "$stage/usr/share/doc/syncclipboard/"
install -Dm644 "$root/libuiohook/COPYING.md" "$stage/usr/share/doc/syncclipboard/libuiohook/COPYING.md"
install -Dm644 "$root/libuiohook/COPYING.LESSER.md" "$stage/usr/share/doc/syncclipboard/libuiohook/COPYING.LESSER.md"
install -Dm644 "$root/magick-native/License.txt" "$stage/usr/share/doc/syncclipboard/Magick.Native-LICENSE"
install -Dm644 "$root/imagemagick/LICENSE" "$stage/usr/share/doc/syncclipboard/ImageMagick-LICENSE"
cat > "$stage/DEBIAN/control" <<CONTROL
Package: syncclipboard
Version: $PACKAGE_VERSION
Architecture: amd64
Maintainer: SyncClipboard UOS packaging <https://github.com/leecaiy04/SyncClipboard/issues>
Section: utils
Priority: optional
Recommends: python3
Depends: libc6 (>= 2.28), libstdc++6, libgcc1 | libgcc-s1, libgssapi-krb5-2, libicu63 | libicu66 | libicu67 | libicu70 | libicu72 | libicu74 | libicu76, libssl1.1 | libssl3 | libssl3t64, zlib1g, libfontconfig1, libfreetype6, libglib2.0-0 | libglib2.0-0t64, libdbus-1-3, libice6, libsm6, libx11-6, libx11-xcb1, libxcb1, libxcursor1, libxext6, libxfixes3, libxi6, libxrandr2, libxrender1, libxt6, libxtst6, libxkbcommon0, libxkbcommon-x11-0, libpng16-16, libjpeg62-turbo, libwebp6 | libwebp7, libwebpdemux2, libwebpmux3, libtiff5 | libtiff6, liblcms2-2, libxml2, libopenjp2-7, libheif1, libbz2-1.0, liblzma5, liblqr-1-0
Description: SyncClipboard desktop client for UOS 20 amd64
 Cross-platform clipboard synchronization and local clipboard history.
CONTROL

deb="$output/SyncClipboard-3.3.5-UOS20-amd64.deb"
dpkg-deb --root-owner-group --uniform-compression -Zxz --build "$stage" "$deb"
members=$(ar t "$deb")
printf '%s\n' "$members"
test "$members" = "$(printf 'debian-binary\ncontrol.tar.xz\ndata.tar.xz')"
dpkg-deb -I "$deb"
dpkg-deb -c "$deb"
