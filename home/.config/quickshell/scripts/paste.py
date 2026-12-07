#!/usr/bin/env python3
"""Press Ctrl+V (and Enter with --enter) through a short-lived virtual keyboard.

Used by the reply card for apps that can't take a reply from a notification (Discord):
the bar copies the text, brings the app forward, checks it really is focused, then runs this.
Needs write access to /dev/uinput (logged-in users have it) and python-evdev.
"""
import sys, time
from evdev import UInput, ecodes as e

ui = UInput({e.EV_KEY: [e.KEY_LEFTCTRL, e.KEY_V, e.KEY_ENTER]}, name="qsbar-paste")
try:
    time.sleep(0.35)   # give the compositor a moment to notice the new keyboard

    def tap(*keys):
        for k in keys:
            ui.write(e.EV_KEY, k, 1)
        ui.syn()
        time.sleep(0.03)
        for k in reversed(keys):
            ui.write(e.EV_KEY, k, 0)
        ui.syn()
        time.sleep(0.03)

    tap(e.KEY_LEFTCTRL, e.KEY_V)
    if "--enter" in sys.argv:
        time.sleep(0.2)
        tap(e.KEY_ENTER)
    time.sleep(0.1)
finally:
    ui.close()
