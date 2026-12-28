#!/bin/sh
if [ ! -e "$HOME/.config/hyperos/monitor-ddc" ]; then
    export POWERDEVIL_NO_DDCUTIL=1
    if [ -e "$HOME/.config/hyperos/.monitor-soft" ]; then (python3 /usr/share/hyperos/brightness_ddc.py soft >/dev/null 2>&1 &)
    else python3 /usr/share/hyperos/brightness_ddc.py soft >/dev/null 2>&1; mkdir -p "$HOME/.config/hyperos"; : > "$HOME/.config/hyperos/.monitor-soft"; fi
else
    python3 /usr/share/hyperos/brightness_ddc.py monitor >/dev/null 2>&1 || true
fi
