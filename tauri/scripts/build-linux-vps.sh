#!/usr/bin/env bash
# Syncs the web app into tauri/src, builds Linux x64 and ARM64 binaries,
# debs and rpms in the VPS Docker container, and copies them next to weblinks.html.
set -euo pipefail

TAURI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$(cd "$TAURI_DIR/.." && pwd)"
VERSION="$(tr -d '\r\n[:space:]' < "$APP_DIR/VERSION")"
CONTAINER="dominos-tauri-build"
HOST_WORK="/root/dominos-tauri-build/work/weblinks"   # on the VPS, mounted as /work in the container
WORK="/work/weblinks"                                  # same folder inside the container
# Reuse scalpel's cargo target dir when present: dependencies are identical, so
# only the weblinks crate compiles (~minutes instead of a fresh Tauri build).
HOST_CACHE="/root/dominos-tauri-build/work/scalpel/tauri/src-tauri/target"

"$TAURI_DIR/scripts/sync-web.sh"

tar -czf - -C "$APP_DIR" --exclude='tauri/node_modules' --exclude='tauri/src-tauri/target' --exclude='tauri/src-tauri/gen' tauri \
  | ssh radius "rm -rf $HOST_WORK && mkdir -p $HOST_WORK && tar -xzf - -C $HOST_WORK"

ssh radius "cat > $HOST_WORK/build-x64.sh <<'EOF'
#!/bin/bash
export PATH=/root/.cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
rm -f $WORK/x64-build.exit
cd $WORK/tauri
npm install --no-audit --no-fund > $WORK/npm.log 2>&1 || { echo 1 > $WORK/x64-build.exit; exit 1; }
if [ -d $WORK/../scalpel/tauri/src-tauri/target ]; then export CARGO_TARGET_DIR=$WORK/../scalpel/tauri/src-tauri/target; fi
CARGO_BUILD_JOBS=2 npx tauri build --bundles deb,rpm > $WORK/x64-build.log 2>&1
rc=\$?
echo \$rc > $WORK/x64-build.exit
exit \$rc
EOF
cat > $HOST_WORK/build-arm64.sh <<'EOF'
#!/bin/bash
export PATH=/root/.cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
rm -f $WORK/arm64-build.exit
cd $WORK/tauri
export CC_aarch64_unknown_linux_gnu=/usr/local/bin/aarch64-sysroot-gcc
export CXX_aarch64_unknown_linux_gnu=/usr/local/bin/aarch64-sysroot-g++
export AR_aarch64_unknown_linux_gnu=/usr/bin/aarch64-linux-gnu-ar
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=/usr/local/bin/aarch64-sysroot-gcc
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_SYSROOT_DIR=/opt/arm64-sysroot
export PKG_CONFIG_LIBDIR=/opt/arm64-sysroot/usr/lib/aarch64-linux-gnu/pkgconfig:/opt/arm64-sysroot/usr/share/pkgconfig:/usr/share/pkgconfig
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS='-C link-arg=-Wl,-rpath-link,/opt/arm64-sysroot/usr/lib/aarch64-linux-gnu -C link-arg=-Wl,-rpath-link,/opt/arm64-sysroot/lib/aarch64-linux-gnu'
if [ -d $WORK/../scalpel/tauri/src-tauri/target ]; then export CARGO_TARGET_DIR=$WORK/../scalpel/tauri/src-tauri/target; fi
export CARGO_BUILD_JOBS=2
npx tauri build --target aarch64-unknown-linux-gnu --bundles deb,rpm > $WORK/arm64-build.log 2>&1
rc=\$?
echo \$rc > $WORK/arm64-build.exit
exit \$rc
EOF
chmod +x $HOST_WORK/build-x64.sh $HOST_WORK/build-arm64.sh"

wait_for_build() {
  local arch="$1"
  while ! ssh radius "test -f $HOST_WORK/$arch-build.exit"; do sleep 10; done
  local rc
  rc="$(ssh radius "cat $HOST_WORK/$arch-build.exit" | tr -d '\r\n')"
  if [[ "$rc" != "0" ]]; then
    echo "Linux $arch build failed (exit $rc):" >&2
    ssh radius "tail -40 $HOST_WORK/$arch-build.log $HOST_WORK/npm.log 2>/dev/null" >&2
    exit 1
  fi
}

echo "Building Linux x64 in container..."
ssh radius "docker exec -d $CONTAINER bash $WORK/build-x64.sh"
wait_for_build x64
echo "Building Linux ARM64 in container..."
ssh radius "docker exec -d $CONTAINER bash $WORK/build-arm64.sh"
wait_for_build arm64

TARGET="$HOST_WORK/tauri/src-tauri/target"
if ssh radius "test -d $HOST_CACHE"; then TARGET="$HOST_CACHE"; fi
TAR="$HOST_WORK/weblinks-linux-$VERSION.tar.gz"

# Exact filenames only: $TARGET is a shared cargo cache also holding other apps' bundles.
X64_BIN="release/weblinks"
X64_DEB="release/bundle/deb/WebLinks_${VERSION}_amd64.deb"
X64_RPM="release/bundle/rpm/WebLinks-${VERSION}-1.x86_64.rpm"
ARM_BIN="aarch64-unknown-linux-gnu/release/weblinks"
ARM_DEB="aarch64-unknown-linux-gnu/release/bundle/deb/WebLinks_${VERSION}_arm64.deb"
ARM_RPM="aarch64-unknown-linux-gnu/release/bundle/rpm/WebLinks-${VERSION}-1.aarch64.rpm"
ARTIFACTS=("$X64_BIN" "$X64_DEB" "$X64_RPM" "$ARM_BIN" "$ARM_DEB" "$ARM_RPM")

ssh radius "cd $TARGET || exit 1
for f in ${ARTIFACTS[*]}; do
  if [ ! -f \"\$f\" ]; then echo \"Missing build artifact: $TARGET/\$f\" >&2; exit 1; fi
done
printf '%s\n' ${ARTIFACTS[*]} > $HOST_WORK/artifacts.txt
tar -czf $TAR -T $HOST_WORK/artifacts.txt"
scp -q "radius:$TAR" "$APP_DIR/.weblinks-linux-$VERSION.tar.gz"
ssh radius "rm -f $TAR $HOST_WORK/artifacts.txt"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
tar -xzf "$APP_DIR/.weblinks-linux-$VERSION.tar.gz" -C "$STAGE"
rm -f "$APP_DIR/.weblinks-linux-$VERSION.tar.gz"

# Git Bash's cygpath resolves a bare `weblinks` to `weblinks.exe` when that file
# exists, which once overwrote the Windows exes; build Windows paths from the
# directory plus the literal destination name and copy via .NET File.Copy.
copy_to_app() {
  local src="$1" dest="$2" destdir destname
  destdir="$(cygpath -w "$(dirname "$2")")"
  destname="$(basename "$2")"
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
      powershell.exe -NoProfile -Command "\$ErrorActionPreference='Stop'; [System.IO.File]::Copy('$(cygpath -w "$1")', '$destdir\\$destname', \$true)" ;;
    *) cp "$src" "$dest" ;;
  esac
}

copy_to_app "$STAGE/$X64_BIN" "$APP_DIR/weblinks"
copy_to_app "$STAGE/$X64_DEB" "$APP_DIR/weblinks.deb"
copy_to_app "$STAGE/$X64_RPM" "$APP_DIR/weblinks.rpm"
copy_to_app "$STAGE/$ARM_BIN" "$APP_DIR/weblinks-arm64"
copy_to_app "$STAGE/$ARM_DEB" "$APP_DIR/weblinks-arm64.deb"
copy_to_app "$STAGE/$ARM_RPM" "$APP_DIR/weblinks-arm64.rpm"

chmod +x "$APP_DIR/weblinks" "$APP_DIR/weblinks-arm64" 2>/dev/null || true
echo "Linux builds $VERSION placed in $APP_DIR: weblinks, weblinks.deb, weblinks.rpm, weblinks-arm64, weblinks-arm64.deb, weblinks-arm64.rpm"
