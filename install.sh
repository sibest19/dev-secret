#!/usr/bin/env bash
# Copyright (c) 2026 Simone Andreani
# SPDX-License-Identifier: AGPL-3.0-or-later
# See https://www.gnu.org/licenses/agpl-3.0.html for the license and warranty disclaimer.

set -euo pipefail
IFS=$'\n\t'

SCRIPT_NAME="dev-secret"
# The release this installer installs, and the SHA256 of its dev-secret asset.
# Both are pinned by `make update-hash` and checked by `make check-hash`.
VERSION="0.5.0"
EXPECTED_SHA256="3f9ad76e3b57b084f2b35921b9918ec9954576cb3a0d90e6b083c47fb480f3bc"
SCRIPT_DOWNLOAD_URL="https://github.com/sibest19/dev-secret/releases/download/v$VERSION/dev-secret"
INSTALL_DIR="${DEV_SECRET_INSTALL_DIR:-$HOME/.local/bin}"
TARGET="$INSTALL_DIR/$SCRIPT_NAME"

say() { printf '%s\n' "$*"; }
die() {
	printf 'Error: %s\n' "$*" >&2
	exit 1
}

[[ "${OSTYPE:-}" == darwin* ]] || die "$SCRIPT_NAME requires macOS."
command -v curl >/dev/null 2>&1 || die "curl not found."
command -v bash >/dev/null 2>&1 || die "bash not found."
command -v shasum >/dev/null 2>&1 || die "shasum not found."
command -v security >/dev/null 2>&1 || die "macOS security command not found."

mkdir -p "$INSTALL_DIR"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

say "Downloading $SCRIPT_DOWNLOAD_URL"
curl -fsSL "$SCRIPT_DOWNLOAD_URL" -o "$tmp"

actual_sha256="$(shasum -a 256 "$tmp" | awk '{print $1}')"
if [[ "$actual_sha256" != "$EXPECTED_SHA256" ]]; then
	die "Integrity check failed.
  expected: $EXPECTED_SHA256
  got:      $actual_sha256
The downloaded file does not match the expected checksum. Aborting."
fi

bash -n "$tmp"
chmod +x "$tmp"
mv "$tmp" "$TARGET"
trap - EXIT

say "Installed $SCRIPT_NAME $VERSION to $TARGET"

case ":$PATH:" in
*":$INSTALL_DIR:"*) ;;
*)
	say "Note: $INSTALL_DIR is not in PATH. Add this to your shell config:"
	say "  export PATH=\"$INSTALL_DIR:\$PATH\""
	;;
esac

"$TARGET" doctor || true

# Match dev-secret's keychain path and existence check.
keychain_name="${DEV_SECRET_KEYCHAIN_NAME:-dev-secrets}"
keychain_path="${DEV_SECRET_KEYCHAIN_PATH:-$HOME/Library/Keychains/$keychain_name.keychain-db}"
if [[ ! -f "$keychain_path" ]]; then
	say "Run: $SCRIPT_NAME init"
fi
