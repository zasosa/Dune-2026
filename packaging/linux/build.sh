#!/usr/bin/env bash
# build.sh PROGRAM DATA OUT VERSION : makes the .deb and the .AppImage
set -euo pipefail
program="$1"; data="$2"; out="$3"; version="$4"
here="$(cd "$(dirname "$0")" && pwd)"; root="$here/../.."
stage="$(mktemp -d)"; trap 'rm -rf "$stage"' EXIT; mkdir -p "$out"
fill() { # the same tree serves both packages
  mkdir -p "$1/usr/bin" "$1/usr/share/sunrift" "$1/usr/share/doc/sunrift" "$1/usr/share/applications" "$1/usr/share/icons/hicolor/256x256/apps"
  install -m755 "$program" "$1/usr/bin/sunrift"; cp -R "$data" "$1/usr/share/sunrift/SunriftData"
  cp "$root/README.md" "$root/NOTICE.md" "$root/engine/LICENSE-GPL" "$root/engine/LEGAL.md" "$1/usr/share/doc/sunrift/"; cp -R "$root/engine/LICENSES" "$1/usr/share/doc/sunrift/"
  cp "$here/sunrift.desktop" "$1/usr/share/applications/"; cp "$root/packaging/icon.png" "$1/usr/share/icons/hicolor/256x256/apps/sunrift.png"
}
deb="$stage/deb"; fill "$deb"; mkdir -p "$deb/DEBIAN"
cat > "$deb/DEBIAN/control" <<C
Package: sunrift
Version: $version
Section: games
Priority: optional
Architecture: amd64
Depends: libc6, libasound2 | libasound2t64, libvulkan1, libxkbcommon0
Recommends: mesa-vulkan-drivers, libxkbcommon-x11-0
Maintainer: Sunrift <noreply@github.com>
Homepage: https://github.com/zasosa/Dune-2026
Description: Desert real-time strategy game
 Build a base, mine ember and fight for the desert. Based on VERA20K.
C
dpkg-deb --root-owner-group -Zxz --build "$deb" "$out/Sunrift-$version-linux.deb"
[ "${SKIP_APPIMAGE:-}" ] && exit 0
app="$stage/Sunrift.AppDir"; fill "$app"
ln -s usr/bin/sunrift "$app/AppRun"; cp "$here/sunrift.desktop" "$app/"; cp "$root/packaging/icon.png" "$app/sunrift.png"; cp "$root/packaging/icon.png" "$app/.DirIcon"
fetch() { curl -sSfL --retry 3 -o "$2" "$1"; echo "$3  $2" | sha256sum --check --strict --quiet; }
fetch https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage "$stage/tool" ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
fetch https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 "$stage/runtime" 2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
chmod +x "$stage/tool"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$stage/tool" --no-appstream --runtime-file "$stage/runtime" "$app" "$out/Sunrift-$version-linux.AppImage"
