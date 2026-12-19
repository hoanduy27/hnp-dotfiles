#!/usr/bin/env bash
# Step 41 — build Quickshell from source (not packaged for Ubuntu) and
# install it to /usr/local (provides `qs` / `quickshell`).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

QS_VERSION="${QS_VERSION:-v0.3.2}"
SRC="$HOME/.cache/hnp-build/quickshell"

if have qs && qs --version 2>/dev/null | grep -q "${QS_VERSION#v}"; then
    ok "quickshell $QS_VERSION already installed"; exit 0
fi

log "Fetching quickshell $QS_VERSION"
rm -rf "$SRC"; mkdir -p "$(dirname "$SRC")"
git clone --depth 1 --branch "$QS_VERSION" https://git.outfoxxed.me/quickshell/quickshell "$SRC" \
  || git clone --depth 1 --branch "$QS_VERSION" https://github.com/quickshell-mirror/quickshell "$SRC"

log "Configuring"
# CRASH_HANDLER needs cpptrace, which Ubuntu does not package.
cmake -S "$SRC" -B "$SRC/build" -GNinja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX=/usr/local \
    -DDISTRIBUTOR="hnp-dotfiles (Ubuntu 26.04)" \
    -DCRASH_HANDLER=OFF

log "Building ($(nproc) jobs)"
cmake --build "$SRC/build" -j"$(nproc)"

log "Installing to /usr/local (sudo)"
sudo cmake --install "$SRC/build"
ok "$(qs --version)"
