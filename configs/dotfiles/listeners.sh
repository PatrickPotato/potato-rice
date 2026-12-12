#!/usr/bin/env bash

# This script provides a central control for managing various background listener scripts.
# It allows starting, stopping, and restarting individual listeners or all registered listeners.

# Define an associative array to store listener names and their full paths.
# Add more listeners here as needed, following the format:
# LISTENERS["short-name"]="full/path/to/script.sh"
declare -A LISTENERS
LISTENERS["gtk-theme-switcher"]="$HOME/.config/dotfiles/listeners/gtk-theme-switcher.sh"
LISTENERS["low-bat-notification"]="$HOME/.config/dotfiles/listeners/low-bat-notification.sh"
# Example for another listener:
# LISTENERS["another-listener"]="$HOME/.config/dotfiles/listeners/another-listener.sh"

# Function to start a specific listener script
start_listener() {
    local script_name="$1"
    local init_flag="$2" # New argument for initialization flag
    local script_path="${LISTENERS[$script_name]}"

    if [ -z "$script_path" ]; then
        echo "Error: el listener '$script_name' no está registrado."
        return 1
    fi

    echo "Intentando iniciar '$script_name'..."

    # Check if the script file exists and is executable
    if [ ! -f "$script_path" ]; then
        echo "Error: no se encontró el archivo '$script_path' para '$script_name'."
        return 1
    fi
    if [ ! -x "$script_path" ]; then
        echo "Error: el archivo '$script_path' no es ejecutable. Ejecuta 'chmod +x \"$script_path\"'."
        return 1
    fi

    # Check if the script is already running
    if pgrep -f "$script_path" >/dev/null; then
        echo "El listener '$script_name' ya está en ejecución (PID: $(pgrep -f "$script_path"))."
        return 0
    fi

    # Start the script in the background using nohup to detach it from the terminal
    # Redirect stdout and stderr to /dev/null to prevent nohup.out files
    nohup "$script_path" "$init_flag" >/dev/null 2>&1 &
    echo "Listener '$script_name' iniciado correctamente."
}

# Function to stop a specific listener script
stop_listener() {
    local script_name="$1"
    local script_path="${LISTENERS[$script_name]}"

    if [ -z "$script_path" ]; then
        echo "Error: el listener '$script_name' no está registrado."
        return 1
    fi

    echo "Intentando detener '$script_name'..."

    # Find the PID of the running script
    local pid=$(pgrep -f "$script_path")

    if [ -z "$pid" ]; then
        echo "El listener '$script_name' no está en ejecución."
        return 0
    else
        echo "PID(s) de '$script_name': $pid. Enviando SIGTERM..."
        kill $pid
        # Give it a moment to terminate gracefully
        sleep 1
        if pgrep -f "$script_path" >/dev/null; then
            echo "El listener '$script_name' no se detuvo de forma ordenada. Enviando SIGKILL..."
            kill -9 $pid
            echo "Listener '$script_name' detenido a la fuerza."
        else
            echo "Listener '$script_name' detenido correctamente."
        fi
    fi
}

# Function to restart a specific listener script
restart_listener() {
    local script_name="$1"
    echo "Intentando reiniciar '$script_name'..."
    stop_listener "$script_name"
    start_listener "$script_name"
}

# Main script logic based on command-line arguments
case "$1" in
--startall)
    echo "Iniciando todos los listeners registrados..."
    for key in "${!LISTENERS[@]}"; do
        start_listener "$key"
    done
    echo "Todos los listeners registrados procesados."
    ;;
--stopall)
    echo "Deteniendo todos los listeners registrados..."
    for key in "${!LISTENERS[@]}"; do
        stop_listener "$key"
    done
    echo "Todos los listeners registrados procesados."
    ;;
--restartall)
    echo "Reiniciando todos los listeners registrados..."
    for key in "${!LISTENERS[@]}"; do
        restart_listener "$key"
    done
    echo "Todos los listeners registrados procesados."
    ;;
--start)
    if [ -z "$2" ]; then
        echo "Error: falta el nombre del listener para la opción --start."
        echo "Uso: $0 --start <nombre_del_listener>"
        exit 1
    fi
    start_listener "$2"
    ;;
--stop)
    if [ -z "$2" ]; then
        echo "Error: falta el nombre del listener para la opción --stop."
        echo "Uso: $0 --stop <nombre_del_listener>"
        exit 1
    fi
    stop_listener "$2"
    ;;
--restart)
    if [ -z "$2" ]; then
        echo "Error: falta el nombre del listener para la opción --restart."
        echo "Uso: $0 --restart <nombre_del_listener>"
        exit 1
    fi
    restart_listener "$2"
    ;;
*)
    echo "Uso: $0 [--startall | --stopall | --restartall | --startall-init | --start <nombre_del_listener> | --stop <nombre_del_listener> | --restart <nombre_del_listener> | --start-init <nombre_del_listener>]"
    echo ""
    echo "Listeners registrados:"
    for key in "${!LISTENERS[@]}"; do
        echo "  - $key"
    done
    exit 1
    ;;
esac
