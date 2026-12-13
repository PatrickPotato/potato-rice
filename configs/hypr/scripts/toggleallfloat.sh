#!/usr/bin/env bash
#     _    _ _  __ _             _
#    / \  | | |/ _| | ___   __ _| |_
#   / _ \ | | | |_| |/ _ \ / _` | __|
#  / ___ \| | |  _| | (_) | (_| | |_
# /_/   \_\_|_|_| |_|\___/ \__,_|\__|
#

"$HOME/.config/dotfiles/scripts/dotfiles-toggle-allfloat"

# Notifications
source "$HOME/.config/dotfiles/scripts/dotfiles-notification-handler"

notify_user \
        --a "Sistema" \
        --m "Ventanas de este escritorio alternadas entre flotante y mosaico"
