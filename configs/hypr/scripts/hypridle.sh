#!/bin/bash
#    __ __              _    ____   
#   / // /_ _____  ____(_)__/ / /__ 
#  / _  / // / _ \/ __/ / _  / / -_)
# /_//_/\_, / .__/_/ /_/\_,_/_/\__/ 
#      /___/_/                      
# 

SERVICE="hypridle"

print_status() {
    if pgrep -x "$SERVICE" >/dev/null ; then
        echo '{"text": "ACTIVO", "class": "active", "tooltip": "Bloqueo de pantalla activo\nIzquierda: desactivar\nDerecha: bloquear pantalla"}'
    else
        echo '{"text": "INACTIVO", "class": "notactive", "tooltip": "Bloqueo de pantalla desactivado\nIzquierda: activar\nDerecha: bloquear pantalla"}'
    fi
}

case "$1" in
    status)
        # Add a tiny delay to avoid race condition on startup
        sleep 0.2
        print_status
        ;;
    toggle)
        if pgrep -x "$SERVICE" >/dev/null ; then
            killall "$SERVICE"
        else
            "$SERVICE" &
        fi
        # Give it a moment to start/stop before checking again
        sleep 0.2
        print_status
        ;;
    *)
        echo "Uso: $0 {status|toggle}"
        exit 1
        ;;
esac