#!/bin/bash
export HOME=/root
export QT_QPA_PLATFORM=xcb
export QT_AUTO_SCREEN_SCALE_FACTOR=1
export SHASTA_KIOSK=1
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/shasta-kiosk}"
mkdir -p "$XDG_RUNTIME_DIR" && chmod 700 "$XDG_RUNTIME_DIR"

xset s off -dpms s noblank 2>/dev/null || true
xsetroot -solid '#0b1020' 2>/dev/null || true
setxkbmap -layout us,kz,ru -option grp:alt_shift_toggle 2>/dev/null || true

if command -v kwin_x11 >/dev/null 2>&1; then
    kwin_x11 --no-kactivities >/dev/null 2>&1 &
    WM_PID=$!
elif command -v openbox >/dev/null 2>&1; then
    openbox >/dev/null 2>&1 &
    WM_PID=$!
else
    WM_PID=""
fi
sleep 1

/opt/shasta-installer/shasta-installer --kiosk
RC=$?

[ -z "$WM_PID" ] || kill "$WM_PID" 2>/dev/null || true
exit "$RC"
