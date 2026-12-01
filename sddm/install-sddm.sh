#!/bin/bash
# Senko SDDM theme installer (needs root):
#   sudo bash sddm/install-sddm.sh [video.mp4]
# Without an argument the live wallpaper from ~/.local/share/wallpapers/senko-live is used.
# Revert: sudo cp /etc/sddm.conf.bak-senko /etc/sddm.conf
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Запусти через sudo"; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
USER_HOME=$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)
VIDEO="${1:-$USER_HOME/.local/share/wallpapers/senko-live/winter-cherry-blossom-60fps.mp4}"
DST=/usr/share/sddm/themes/senko

echo "==> Тема -> $DST"
rm -rf "$DST"
cp -r "$HERE/senko" "$DST"
mkdir -p "$DST/assets" "$DST/fonts"

# SDDM runs as its own user and cannot read the home folder, so the background goes inside the theme
if [ -f "$VIDEO" ]; then
    echo "==> Фон: $VIDEO"
    cp "$VIDEO" "$DST/assets/bg.mp4"
    ffmpeg -v error -y -ss 2 -i "$VIDEO" -frames:v 1 -q:v 3 "$DST/assets/bg.jpg"
else
    echo "Внимание: видео $VIDEO не найдено — будет однотонный фон (поставь обои: ./install.sh --wallpapers)"
fi

echo "==> Шрифты Nunito + Righteous -> /usr/share/fonts/senko-sddm"
mkdir -p /usr/share/fonts/senko-sddm
for f in "$USER_HOME/.local/share/fonts/Nunito/"*.ttf "$USER_HOME/.local/share/fonts/Righteous/"*.ttf; do
    [ -f "$f" ] && cp "$f" /usr/share/fonts/senko-sddm/ && cp "$f" "$DST/fonts/"
done
chmod -R a+rX "$DST" /usr/share/fonts/senko-sddm
fc-cache -f /usr/share/fonts/senko-sddm >/dev/null

echo "==> /etc/sddm.conf: Current=senko (бэкап: /etc/sddm.conf.bak-senko)"
touch /etc/sddm.conf
[ -f /etc/sddm.conf.bak-senko ] || cp /etc/sddm.conf /etc/sddm.conf.bak-senko
if grep -q '^\s*Current=' /etc/sddm.conf; then
    sed -i 's/^\(\s*\)Current=.*/\1Current=senko/' /etc/sddm.conf
else
    printf '\n[Theme]\nCurrent=senko\n' >> /etc/sddm.conf
fi
echo "Готово. Проверка: sddm-greeter-qt6 --test-mode --theme $DST (вход в тест-режиме не работает)"
