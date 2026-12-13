#!/usr/bin/env bash
# __  ______   ____
# \ \/ /  _ \ / ___|
#  \  /| | | | |  _
#  /  \| |_| | |_| |
# /_/\_\____/ \____|
#

# Publish the Wayland environment to systemd and the desktop portals.
#
# The lifecycle of PipeWire, WirePlumber and the xdg-desktop-portal services is
# managed by the user systemd units (and by conf/autostart.lua), so this script
# intentionally does not stop/start them: doing so raced with the session and
# could leave audio or portals in a broken state.

dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=hyprland
