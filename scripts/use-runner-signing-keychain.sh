#!/usr/bin/env bash
# Our own Mac's runner has its own HOME, so it cannot see the login keychain. This gives it a
# keychain that lasts between runs: Xcode makes the signing certificate once and reuses it,
# instead of making a new one on every run until Apple's certificate limit is reached.
set -euo pipefail

keychain="$HOME/Library/Keychains/signing.keychain-db"
password_file="$HOME/.signing-keychain-password"

if [[ ! -f "$keychain" ]]; then
  mkdir -p "$(dirname "$keychain")" "$HOME/Library/Preferences"
  (umask 077 && openssl rand -base64 24 > "$password_file")
  security create-keychain -p "$(cat "$password_file")" "$keychain"
  security set-keychain-settings "$keychain"
fi

password="$(cat "$password_file")"
security unlock-keychain -p "$password" "$keychain"
security list-keychains -d user -s "$keychain"
security default-keychain -d user -s "$keychain"
security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" >/dev/null 2>&1 || true
