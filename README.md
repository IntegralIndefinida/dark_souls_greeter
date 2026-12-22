# Dark Souls III greeter

A login screen for [greetd](https://sr.ht/~kennylevinsen/greetd/) styled as the Dark Souls III title screen.
It is one QML file run by [Quickshell](https://quickshell.org) inside the [cage](https://github.com/cage-kiosk/cage) kiosk compositor.
A wrong password shows YOU DIED; the right one shows BONFIRE LIT, fades to black and starts your session.

![The greeter: the DARK SOULS III logo above a menu with user, password, session and Quit Game](screenshot.png)

## Try it in a window

```sh
./try.sh
```

It runs the greeter against a fake greetd (`dev/fakegreetd.py`). The password is `password`.
Nothing logs in, and Quit Game only prints what it would do.

`./test.sh` runs the same thing with no window and checks a wrong password, the right one, and that every session in the menu is installed.

## Install (Arch Linux)

```sh
sudo ./install.sh
```

It installs greetd, cage and Quickshell, copies the greeter to `/etc/greetd/ds-greeter`,
writes `/etc/greetd/config.toml` (the first run keeps the old one as `config.toml.bak`),
adds gnome-keyring to `/etc/pam.d/greetd` so your login unlocks the keyring,
and makes greetd the display manager from the next boot.

Rollback: `sudo systemctl enable -f lightdm.service` (or your previous display manager).
If the greeter ever fails to start, you get a text login instead; Ctrl+Alt+F2 gives you another one.
The usual cause is a Qt update: if your Quickshell comes from the AUR, rebuild it after each one.

## Controls

| Key | Action |
|---|---|
| Up / Down, Tab / Shift+Tab | Move between user, password, session and Quit Game |
| Left / Right | Change user or session |
| Type | Enter the password (from any row) |
| Backspace / Esc | Delete one character / clear the password |
| Enter | Log in; on Quit Game, power off |

A click on the user or session row also changes it.

## What it shows

- **Users:** accounts in `/etc/passwd` with UID 1000–59999 and a real login shell.
- **Sessions:** Wayland sessions in `/usr/share/wayland-sessions` (not hidden, and with their program installed).
- It remembers the last user and session in `/var/cache/ds-greeter/last`. The first time, it picks Hyprland if installed.

## Limits

- Every PAM prompt gets the password, so OTP or 2FA logins won't work.
- Keys are read as raw text: no input method or compose key.
- The keyboard layout is US. For another one, put `XKB_DEFAULT_LAYOUT=es` (your layout) just before `cage` in `config.toml`, then install.
- Only Wayland sessions; no X11.
- Logging in unlocks only the keyring named `login`, and only if its password is your login password.
  Another keyring unlocks with it if you ticked "unlock automatically" when it last asked.
- Empty passwords are refused, so a stray Enter doesn't count as a failed login.

## Files

| Path | What it is |
|---|---|
| `shell.qml` | The greeter |
| `config.toml` | greetd config: runs the greeter in cage on VT 1 as user `greeter` |
| `install.sh` | System install |
| `try.sh`, `dev/fakegreetd.py` | Run it in a window without logging in |
| `test.sh`, `test.qml` | Test the login with no window |
| `dev/textures.py` | Regenerates `img/` (needs numpy and Pillow) |
| `fonts/` | EB Garamond, under the SIL Open Font License (`fonts/OFL.txt`) |

Fan-made. Not affiliated with FromSoftware or Bandai Namco.
