#!/bin/sh
# Run the tests that need a Rex server, against a private one: its own socket,
# state and home, so your sessions are never touched.
set -eu
cd "$(dirname "$0")/.."
command -v rex >/dev/null || { echo "rex isn't on PATH" >&2; exit 1; }
tmp=$(mktemp -d)
server=
trap '[ -z "$server" ] || kill "$server" 2>/dev/null || true; [ -z "$server" ] || wait "$server" 2>/dev/null || true; rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
mkdir -m 700 "$tmp/home" "$tmp/run" "$tmp/state"
# Without one, zsh asks a new user questions and eats the first keys.
: >"$tmp/home/.zshrc"
env -u REX_SERVER -u REX_CONFIG -u DBUS_SESSION_BUS_ADDRESS \
    HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" XDG_CONFIG_HOME="$tmp/home/.config" \
    XDG_DATA_HOME="$tmp/home/.local/share" XDG_STATE_HOME="$tmp/state" SHELL=/bin/sh \
    rex server run --listen "unix://$tmp/run/t.sock" --state-dir "$tmp/state" --restore=false >"$tmp/log" 2>&1 &
server=$!
n=0
until [ -S "$tmp/run/t.sock" ]; do
    n=$((n + 1))
    [ "$n" -lt 50 ] || { cat "$tmp/log" >&2; exit 1; }
    sleep 0.1
done
LIVE_SOCK="$tmp/run/t.sock" QT_QPA_PLATFORM=offscreen cargo test --locked -p rex-community live:: -- --ignored "$@"
