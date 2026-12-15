#!/usr/bin/env bash
# Captura de pantalla: selecciona un área y la copia al portapapeles.
# Sin notificaciones, sin guardar archivo.
set -euo pipefail

geom="$(slurp -d 2>/dev/null)" || exit 0
[ -n "$geom" ] || exit 0

grim -g "$geom" - | wl-copy --type image/png
