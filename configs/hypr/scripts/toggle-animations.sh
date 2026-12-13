#!/usr/bin/env bash

cache_file="$HOME/.cache/toggle_animation"
animation_conf="$HOME/.config/hypr/conf/animation.lua"
animations_dir="$HOME/.config/hypr/conf/animations"

# Determine the active animation variant (animation.lua does `load_variant`).
variant="$(sed -n 's/^[[:space:]]*local name[[:space:]]*=[[:space:]]*"\(.*\)".*/\1/p' "$animation_conf" | head -n1)"
variant="${variant:-default.lua}"

# If the selected variant disables animations, do not fight it at runtime.
if grep -qE 'enabled[[:space:]]*=[[:space:]]*false' "$animations_dir/$variant" 2>/dev/null; then
    echo ":: Toggle bloqueado: la variante '$variant' tiene las animaciones desactivadas."
    exit 0
fi

if [ -f "$cache_file" ]; then
    hyprctl eval 'hl.config({ animations = { enabled = true } })'
    rm -f "$cache_file"
else
    hyprctl eval 'hl.config({ animations = { enabled = false } })'
    touch "$cache_file"
fi
