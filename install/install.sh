#!/usr/bin/env bash
# New to Rex? This sets up everything on Ubuntu or Arch: snapd, the rex
# command, and this fork's build of Rex Community.
#
#   bash install.sh [user@host]
#
# With user@host, also sets up passwordless SSH to that machine.
# Already have Rex Community? Use update.sh.
set -euo pipefail

RAW=https://raw.githubusercontent.com/nikhilarun17/rexwhichfkingworksforretardedpreggo/main/install

say() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
ok()  { printf '    \033[32mok\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run this as yourself, not with sudo. It asks for your password when it needs it."

say "Installing what's needed"
if command -v apt-get >/dev/null; then
    missing=()
    command -v curl >/dev/null || missing+=(curl)
    command -v snap >/dev/null || missing+=(snapd)
    command -v ssh-copy-id >/dev/null || missing+=(openssh-client)
    if ((${#missing[@]})); then
        sudo apt-get update
        sudo apt-get install -y "${missing[@]}"
    fi
elif command -v pacman >/dev/null; then
    missing=()
    command -v curl >/dev/null || missing+=(curl)
    command -v ssh-copy-id >/dev/null || missing+=(openssh)
    ((${#missing[@]} == 0)) || sudo pacman -S --needed --noconfirm "${missing[@]}"
    if ! command -v snap >/dev/null; then
        # snapd is only in the AUR.
        if command -v yay >/dev/null; then
            yay -S --needed snapd </dev/tty
        elif command -v paru >/dev/null; then
            paru -S --needed snapd </dev/tty
        else
            sudo pacman -S --needed --noconfirm git base-devel
            build=$(mktemp -d)
            trap 'rm -rf "$build"' EXIT
            git clone --depth 1 https://aur.archlinux.org/snapd.git "$build/snapd"
            (cd "$build/snapd" && makepkg -si </dev/tty)
        fi
        command -v snap >/dev/null || die "snapd didn't install. Scroll up for the reason."
    fi
    # Gone until you reboot after a kernel update.
    sudo modprobe -a loop squashfs || die "Can't load the squashfs module. If you just updated the kernel, reboot and run this again."
    [[ -e /snap ]] || sudo ln -s /var/lib/snapd/snap /snap
else
    die "This script knows Ubuntu/Debian and Arch. On anything else with snapd, use update.sh."
fi
sudo systemctl enable --now snapd.socket
echo "    waiting for snapd (the first time takes a minute)"
sudo snap wait system seed.loaded
ok "snapd is running"

say "Installing the rex command"
export PATH="$HOME/.local/bin:$PATH"
if command -v rex >/dev/null; then
    ok "already installed"
elif curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh; then
    ok "installed"
else
    echo "    couldn't install it; carrying on, the app still works with other machines"
fi

# The rest is the same as updating.
here=$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" && pwd)
if [[ -f $here/update.sh && -f $here/install.sh ]]; then
    bash "$here/update.sh" "$@"
else
    next=$(mktemp)
    curl -fsSL -o "$next" "$RAW/update.sh" || die "Couldn't download update.sh. Run this again."
    bash "$next" "$@"
    rm -f "$next"
fi
echo "    If the icon isn't in your app menu yet, log out and back in once."
