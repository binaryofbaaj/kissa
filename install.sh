#!/bin/sh
# kissa installer. Usage:
#   curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/kissa/main/install.sh | sh
# Options (environment): PREFIX=~/.local (install location), KISSA_FROM_SOURCE=1 (build instead of download).
set -eu

REPO="${KISSA_REPO:-binaryofbaaj/kissa}"
PREFIX="${PREFIX:-$HOME/.local}"

say() { printf '\033[38;5;211mkissa\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31mkissa\033[0m %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "This installer is for macOS. On Windows, see install.ps1 in the README."
major=$(sw_vers -productVersion | cut -d. -f1)
[ "$major" -ge 13 ] || fail "kissa needs macOS 13 Ventura or later (this Mac runs $(sw_vers -productVersion))."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ "${KISSA_FROM_SOURCE:-0}" != "1" ] &&
   curl -fsSL "https://github.com/$REPO/releases/latest/download/kissa-macos.tar.gz" -o "$tmp/kissa.tar.gz" 2>/dev/null; then
    tar -xzf "$tmp/kissa.tar.gz" -C "$tmp"
    say "Downloaded the latest release."
else
    if ! xcrun --find swiftc >/dev/null 2>&1; then
        xcode-select --install 2>/dev/null || true
        fail "Building needs Apple's Command Line Tools. Finish their install, then run this again."
    fi
    say "Building from source..."
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$tmp"
    src=$(find "$tmp" -maxdepth 1 -type d -name 'kissa*' | head -n 1)
    (cd "$src" && make -s .build/kissa) || fail "Build failed."
    mkdir -p "$tmp/kissa/bin" && cp "$src/.build/kissa" "$tmp/kissa/bin/"
fi

[ -x "$tmp/kissa/bin/kissa" ] || fail "The download didn't contain kissa."
mkdir -p "$PREFIX/bin"
cp "$tmp/kissa/bin/kissa" "$PREFIX/bin/kissa"
xattr -d com.apple.quarantine "$PREFIX/bin/kissa" 2>/dev/null || true
"$PREFIX/bin/kissa" --help >/dev/null || fail "Installed, but kissa didn't start. Try KISSA_FROM_SOURCE=1."

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *)
        rc="$HOME/.zshrc"
        [ "${SHELL##*/}" = "bash" ] && rc="$HOME/.bash_profile"
        line="export PATH=\"$PREFIX/bin:\$PATH\""
        if ! grep -qsF "$line" "$rc"; then
            printf '\n# Added by the kissa installer\n%s\n' "$line" >> "$rc"
            say "Added $PREFIX/bin to your PATH in $rc. Open a new terminal tab to use it."
        fi
        ;;
esac

say "Installed. Run:  kissa"
say "For your real weather:  kissa --city \"Your City\""
say "Uninstall:  rm \"$PREFIX/bin/kissa\" && rm -rf ~/.config/kissa"
