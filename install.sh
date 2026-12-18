#!/bin/sh
# Installs the greeter and makes greetd the display manager (on next boot). Run: sudo ./install.sh
# Rollback: sudo systemctl enable -f lightdm.service
set -eu
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "run with sudo" >&2; exit 1; }

pacman -S --needed greetd cage
command -v quickshell >/dev/null || pacman -S --needed quickshell

install -Dm644 -t /etc/greetd/ds-greeter shell.qml
install -Dm644 -t /etc/greetd/ds-greeter/fonts fonts/*
install -Dm644 -t /etc/greetd/ds-greeter/img img/*
[ -f /etc/greetd/config.toml.bak ] || cp /etc/greetd/config.toml /etc/greetd/config.toml.bak # first run only: keep greetd's own config
install -Dm644 config.toml /etc/greetd/config.toml
install -d -o greeter -g greeter /var/cache/ds-greeter # remembers the last user and session
# Unlock the login keyring with the login password. No auto_start: the greeter user shares this PAM
# service, and the daemon is socket-activated by systemd anyway. '-' skips it if gnome-keyring is absent.
grep -q pam_gnome_keyring /etc/pam.d/greetd ||
    printf '%s\n' '-auth      optional     pam_gnome_keyring.so' '-session   optional     pam_gnome_keyring.so' >> /etc/pam.d/greetd

# -f replaces the display-manager.service alias held by the current DM.
systemctl enable -f greetd.service
echo "Done. Reboot to rest at the bonfire. Rollback: sudo systemctl enable -f lightdm.service"
