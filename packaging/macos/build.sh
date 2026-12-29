#!/usr/bin/env bash
# build.sh PROGRAM DATA OUT VERSION : makes Sunrift.app on a disk image (signed ad hoc, not notarized)
set -euo pipefail
program="$1"; data="$2"; out="$3"; version="$4"
here="$(cd "$(dirname "$0")" && pwd)"; root="$here/../.."
stage="$(mktemp -d)"; trap 'rm -rf "$stage"' EXIT; mkdir -p "$out" "$stage/disk"
app="$stage/disk/Sunrift.app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
sed "s/@VERSION@/$version/g" "$here/Info.plist.in" > "$app/Contents/Info.plist"; plutil -lint "$app/Contents/Info.plist"
install -m755 "$program" "$app/Contents/MacOS/Sunrift"; cp -R "$data" "$app/Contents/Resources/SunriftData"
cp -R "$root/README.md" "$root/NOTICE.md" "$root/engine/LICENSE-GPL" "$root/engine/LEGAL.md" "$root/engine/LICENSES" "$app/Contents/Resources/"
set="$stage/Sunrift.iconset"; mkdir "$set"
for s in 16 32 128 256 512; do
  sips -s format png -z $s $s "$root/packaging/icon.png" --out "$set/icon_${s}x${s}.png" >/dev/null
  sips -s format png -z $((s*2)) $((s*2)) "$root/packaging/icon.png" --out "$set/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns -o "$app/Contents/Resources/Sunrift.icns" "$set"
codesign --force --deep --sign - "$app"; codesign --verify --strict "$app"
ln -s /Applications "$stage/disk/Applications"
for i in 1 2 3; do hdiutil create -volname Sunrift -srcfolder "$stage/disk" -ov -format UDZO "$out/Sunrift-$version-macos.dmg" && exit 0; sleep 5; done; exit 1
