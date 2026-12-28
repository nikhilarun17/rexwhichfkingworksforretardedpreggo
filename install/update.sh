#!/usr/bin/env bash
# You already have Rex Community (from the store, or from one of the earlier
# setup scripts): switch to the newest build of this fork.
#
#   bash update.sh [user@host]
#
# Keeps your settings, sessions, saved hosts and any tunnel you set up. With
# user@host, also sets up passwordless SSH to that machine. Run it again any
# time to update; this build doesn't update itself.
#
# To go back to the store version:
#   sudo snap refresh rex-community --amend --stable
set -euo pipefail

REPO=nikhilarun17/rexwhichfkingworksforretardedpreggo
URL=https://github.com/$REPO/releases/download/focus
HOST=${1:-}

say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '    \033[32mok\033[0m %s\n' "$*"; }
note() { printf '    \033[33m!\033[0m %s\n' "$*"; }
die()  { printf '\n\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run this as yourself, not with sudo. It asks for your password when it needs it."
[[ -z $HOST || $HOST =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*@[A-Za-z0-9][A-Za-z0-9._-]*$ ]] \
    || die "Give the machine as user@host, like me@192.168.1.20 (got '$HOST')."
command -v snap >/dev/null || die "snapd isn't installed. Use install.sh instead of update.sh."
command -v curl >/dev/null || die "curl isn't installed."
case $(uname -m) in
    x86_64) ARCH=amd64 ;;
    aarch64) ARCH=arm64 ;;
    *) die "There's no build for $(uname -m)." ;;
esac

say "Downloading Rex Community ($ARCH)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
SNAP=rex-community_$ARCH.snap
curl -fsSL --retry 3 -o "$TMP/SHA256SUMS" "$URL/SHA256SUMS" \
    || die "Couldn't reach the download. Check your internet, or try again in a few minutes."
curl -fL --retry 3 --progress-bar -o "$TMP/$SNAP" "$URL/$SNAP" || die "The download failed partway. Run this again."
(cd "$TMP" && grep " $SNAP\$" SHA256SUMS | sha256sum -c --quiet -) \
    || die "The download doesn't match its checksum. A new build may be going up; try again in a few minutes."
ok "downloaded and checked"

say "Installing (asks for your password)"
# From the store these come along; from a file they don't.
for s in mesa-2604 gtk-common-themes; do
    snap list "$s" >/dev/null 2>&1 || sudo snap install "$s"
done
if pgrep -u "$EUID" -f '^/snap/rex-community/.*/rex-community' >/dev/null; then
    note "Rex is open. Its sessions keep running, but the window has to close for this."
    read -r -p "    Close it now? [Y/n] " answer </dev/tty || answer=n
    [[ $answer != [nN]* ]] || die "Close Rex Community, then run this again."
    pkill -u "$EUID" -f '^/snap/rex-community/.*/rex-community' || true
    sleep 1
fi
sudo snap install --dangerous "$TMP/$SNAP"
connect() { sudo snap connect "$@" 2>/dev/null || note "couldn't connect $1"; }
connect rex-community:gpu-2604 mesa-2604:gpu-2604
connect rex-community:icon-themes gtk-common-themes:icon-themes
# Lets the app's ssh use your keys, so user@host works.
connect rex-community:ssh-keys
ok "installed"

say "Connecting the app to Rex on this computer"
export PATH="$HOME/.local/bin:$PATH"
if ! command -v rex >/dev/null; then
    note "the rex command isn't installed, so the app can only show other machines."
    note "To add it: curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh, then run this again."
else
    rex server status >/dev/null 2>&1 || rex server install >/dev/null 2>&1 || rex server start >/dev/null 2>&1 || true
    for _ in {1..10}; do rex server status >/dev/null 2>&1 && break; sleep 1; done
    if sh /snap/rex-community/current/bin/rex-host-bridge >/dev/null 2>&1; then
        ok "this computer's terminals show in the app"
    else
        note "couldn't connect it. To see why: sh /snap/rex-community/current/bin/rex-host-bridge"
    fi
fi

if [[ -n $HOST ]]; then
    say "Setting up SSH to $HOST"
    mkdir -p ~/.ssh && chmod 700 ~/.ssh
    KEY=
    for k in ~/.ssh/id_ed25519 ~/.ssh/id_ecdsa ~/.ssh/id_rsa; do
        [[ -f $k && -f $k.pub ]] && { KEY=$k; break; }
    done
    if [[ -z $KEY ]]; then
        [[ ! -e ~/.ssh/id_ed25519 ]] || die "~/.ssh/id_ed25519 has no .pub file next to it. Make one with: ssh-keygen -y -f ~/.ssh/id_ed25519 > ~/.ssh/id_ed25519.pub"
        KEY=~/.ssh/id_ed25519
        ssh-keygen -q -t ed25519 -N "" -f "$KEY"
        ok "made an SSH key"
    fi
    if ssh -o BatchMode=yes -o ConnectTimeout=5 "$HOST" true 2>/dev/null; then
        ok "you can already log in"
    else
        echo "    If it asks to trust the machine, type yes. Then type the password for $HOST, just this once."
        ssh-copy-id -o ConnectTimeout=8 -i "$KEY.pub" "$HOST" </dev/tty \
            || die "Couldn't log in to $HOST. Rex is installed; once you're on the same network, run: ssh-copy-id $HOST"
        ok "no password needed from now on"
    fi
    if ssh -o BatchMode=yes -o ConnectTimeout=5 "$HOST" 'command -v rex >/dev/null || test -x ~/.local/bin/rex' 2>/dev/null; then
        ok "Rex is installed there"
    else
        note "Rex isn't installed on $HOST. Install it there too: curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh"
    fi
fi

say "Done"
echo "    Open Rex Community. To add a machine: Settings > Remote Hosts > add, and type ${HOST:-user@host}."
