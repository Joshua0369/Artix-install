#!/usr/bin/env bash
# setup-pcmanfm.sh - install and configure pcmanfm (GTK3) with dark mode
# For Artix (dinit) + dwl + foot. Safe to re-run.

set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user, not root (it uses sudo when needed)."
    exit 1
fi

echo "==> Installing packages"
# Note: the package is 'pcmanfm' (GTK3 build), NOT 'pcmanfm-gtk3'.
# udisks2 is usually already installed; --needed skips it.
sudo pacman -S --needed --noconfirm \
    pcmanfm gvfs udisks2 xarchiver \
    gnome-themes-extra papirus-icon-theme \
    ffmpegthumbnailer tumbler

echo "==> Creating missing folders"
# pcmanfm warns if ~/Templates is missing
mkdir -p "$HOME/Templates"
mkdir -p "$HOME/.config/gtk-3.0"
mkdir -p "$HOME/.config/libfm"

echo "==> Writing GTK3 dark theme settings"
GTK_INI="$HOME/.config/gtk-3.0/settings.ini"
if [ -f "$GTK_INI" ] && ! grep -q "Adwaita-dark" "$GTK_INI"; then
    cp "$GTK_INI" "$GTK_INI.bak"
    echo "    existing settings.ini backed up to settings.ini.bak"
fi
cat > "$GTK_INI" <<'EOF'
[Settings]
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Sans 10
gtk-application-prefer-dark-theme=1
EOF

echo "==> Setting foot as the terminal for 'Open in terminal'"
LIBFM="$HOME/.config/libfm/libfm.conf"
if [ ! -f "$LIBFM" ]; then
    printf '[config]\nterminal=foot\n' > "$LIBFM"
elif grep -q '^terminal=' "$LIBFM"; then
    sed -i 's/^terminal=.*/terminal=foot/' "$LIBFM"
elif grep -q '^\[config\]' "$LIBFM"; then
    sed -i '/^\[config\]/a terminal=foot' "$LIBFM"
else
    printf '\n[config]\nterminal=foot\n' >> "$LIBFM"
fi

echo "==> Restarting pcmanfm if it is running"
pkill pcmanfm 2>/dev/null || true

cat <<'EOF'

Done.

Launch with:   pcmanfm 2>/dev/null
(Do not use --desktop, so it won't try to manage a wallpaper under dwl.)

Optional, for dwl: add to config.h and rebuild:
    static const char *pcmanfmcmd[] = { "pcmanfm", NULL };
    { MODKEY, XKB_KEY_e, spawn, {.v = pcmanfmcmd} },

If it ever opens light, add this to your dwl startup script:
    export GTK_THEME=Adwaita:dark

If trash or USB mounting misbehave, start dwl with a session bus:
    exec dbus-run-session dwl

The GLib-GIO-CRITICAL and "focus-padding deprecated" warnings are harmless.
EOF
