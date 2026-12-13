#!/usr/bin/env bash

# This script monitors changes to the GTK settings.ini file
# and automatically switches the 'matugen' theme between light and dark
# based on the 'gtk-application-prefer-dark-theme' setting.

# Path to the GTK settings file
SETTINGS_FILE="$HOME/.config/gtk-3.0/settings.ini"
SETTINGS_DIR="$HOME/.config/gtk-3.0"
SETTINGS_BASENAME=$(basename "$SETTINGS_FILE")

# Ensure inotify-tools is installed
if ! command -v inotifywait &> /dev/null
then
    echo "Error: inotifywait no está instalado."
    echo "Instálalo con 'sudo pacman -S inotify-tools' en Arch o con el gestor de paquetes de tu distribución."
    exit 1
fi

echo "Vigilando cambios en $SETTINGS_FILE..."
echo "Pulsa Ctrl+C para detener."

# Function to apply the theme based on the current settings
apply_theme() {
    # Check if the settings file exists
    if [ ! -f "$SETTINGS_FILE" ]; then
        echo "Error: no se encontró $SETTINGS_FILE. Comprueba que el archivo exista."
        return 1
    fi

    MATUGEN_BIN="matugen"
    PALETTE_FILE="$HOME/.config/dotfiles/settings/theme-palette"
    COLORS_JSON="$HOME/.config/dotfiles/colors/colors.json"
    ADAPTIVE_JSON="$HOME/.config/dotfiles/colors/adaptive-palette.json"

    # Las paletas fijas no dependen del fondo ni del modo claro/oscuro de GTK.
    if [ -f "$PALETTE_FILE" ]; then
        PALETTE_MODE="$(tr -d '[:space:]' < "$PALETTE_FILE")"
        case "$PALETTE_MODE" in
            solid|fondo|gris|negra|pureblack)
                echo "Paleta fija '$PALETTE_MODE' activa; se omite el recálculo desde GTK."
                return 0
                ;;
        esac
    fi

    # Extract the value of gtk-application-prefer-dark-theme
    # We use grep to find the line and awk to get the value after the '='
    THEME_PREF=$(grep -E '^gtk-application-prefer-dark-theme=' "$SETTINGS_FILE" | awk -F'=' '{print $2}')

    if [ -z "$THEME_PREF" ]; then
        echo "Aviso: no se encontró el ajuste 'gtk-application-prefer-dark-theme' en $SETTINGS_FILE. Se omite aplicar el tema."
        return 0
    fi

    if [[ "$THEME_PREF" == "1" || "$THEME_PREF" == "true" ]]; then
        echo "Detectada preferencia de tema oscuro (gtk-application-prefer-dark-theme=1/true). Aplicando el tema oscuro de matugen..."
        $MATUGEN_BIN image $(cat ~/.cache/dotfiles/current_wallpaper) --source-color-index 0 -m "dark"
        if [ -s "$COLORS_JSON" ]; then
            mkdir -p "$(dirname "$ADAPTIVE_JSON")"
            cp "$COLORS_JSON" "$ADAPTIVE_JSON"
        fi

        # Update Quickshell theme
        qs ipc call theme-manager reload
        echo "Tema de Quickshell actualizado"

        # Update Dotfiles Settings theme
        qs -p $HOME/.local/share/dotfiles-settings/quickshell ipc call theme-manager reload
        echo "Tema de Ajustes de Dotfiles actualizado"

        # Reload Waybar
        nohup bash -c "$HOME/.config/waybar/launch.sh" > /dev/null 2>&1 &
        disown

        $HOME/.config/hypr/scripts/gtk.sh &

        swaync-client -rs
    elif [[ "$THEME_PREF" == "0" || "$THEME_PREF" == "false" ]]; then
        echo "Detectada preferencia de tema claro (gtk-application-prefer-dark-theme=0/false). Aplicando el tema claro de matugen..."
        $MATUGEN_BIN image $(cat ~/.cache/dotfiles/current_wallpaper) --source-color-index 0 -m "light"
        if [ -s "$COLORS_JSON" ]; then
            mkdir -p "$(dirname "$ADAPTIVE_JSON")"
            cp "$COLORS_JSON" "$ADAPTIVE_JSON"
        fi

        # Update Quickshell theme
        qs ipc call theme-manager reload
        echo "Tema de Quickshell actualizado"

        # Reload Waybar
        nohup bash -c "$HOME/.config/waybar/launch.sh" > /dev/null 2>&1 &
        disown

        $HOME/.config/hypr/scripts/gtk.sh &

        swaync-client -rs
    else
        echo "Aviso: valor inesperado para gtk-application-prefer-dark-theme: $THEME_PREF. Se esperaba 0/1/true/false. Se omite aplicar el tema."
    fi
}

# Loop indefinitely, reading output from inotifywait
inotifywait -m -q -e close_write,moved_to "$SETTINGS_DIR" | while read -r dir events filename; do
    if [[ "$filename" == "$SETTINGS_BASENAME" ]]; then
        echo "Cambio detectado en $SETTINGS_FILE. Reaplicando el tema..."
        apply_theme
    fi
done