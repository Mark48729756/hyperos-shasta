#!/bin/sh
if [ ! -e "$HOME/.config/hyperos/monitor-ddc" ]; then
    export POWERDEVIL_NO_DDCUTIL=1
    python3 /usr/share/hyperos/brightness_ddc.py soft >/dev/null 2>&1 || true
else
    python3 /usr/share/hyperos/brightness_ddc.py monitor >/dev/null 2>&1 || true
fi
