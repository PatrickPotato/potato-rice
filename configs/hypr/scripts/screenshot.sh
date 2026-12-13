#!/usr/bin/env bash
# Capturadora de pantalla: capturas + control de grabación de OBS.
# La interfaz y toda la lógica están en capturadora.py. No se envían
# notificaciones de escritorio: los avisos se muestran en la ventana.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

exec python3 "$SCRIPT_DIR/capturadora.py" "$@"
